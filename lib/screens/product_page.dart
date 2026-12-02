import 'package:flutter/material.dart';
import '../services/cart_service.dart';
import '../services/wishlist_service.dart';
import 'cart_page.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
class ProductPage extends StatefulWidget {
  final dynamic product;
  final CartService cartService = CartService();

  ProductPage({
    super.key,
    required this.product,
  });

  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  bool isAddingToCart = false;
  String? selectedVariantId;
  Map<String, String> selectedOptions = {};
  int selectedImageIndex = 0;

  final PageController _pageController = PageController();
  final WishlistService wishlistService = WishlistService();
  bool isWishlisted = false;

  @override
  void initState() {
    super.initState();
    loadWishlistStatus();

    final variants = widget.product['variants']['nodes'] as List? ?? [];
    if (variants.isNotEmpty) {
      final firstVariant = variants[0];
      selectedVariantId = firstVariant['id'];

      final variantOptions = firstVariant['selectedOptions'] as List? ?? [];
      for (final option in variantOptions) {
        selectedOptions[option['name'].toString()] = option['value'].toString();
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> loadWishlistStatus() async {
    bool status = await wishlistService.isInWishlist(widget.product['id']);
    if (!mounted) return;
    setState(() => isWishlisted = status);
  }

  Future<void> toggleWishlist() async {
    if (isWishlisted) {
      await wishlistService.removeFromWishlist(widget.product['id']);
    } else {
      await wishlistService.addToWishlist(widget.product['id']);
    }
    if (!mounted) return;
    setState(() => isWishlisted = !isWishlisted);
  }

  Map<String, dynamic>? get selectedVariant {
    final variants = widget.product['variants']['nodes'] as List? ?? [];
    for (final variant in variants) {
      if (variant['id'] == selectedVariantId) {
        return Map<String, dynamic>.from(variant);
      }
    }
    return null;
  }

  bool isOptionAvailable(String optionName, String value) {
    final variants = widget.product['variants']['nodes'] as List? ?? [];
    final currentSelections = Map<String, String>.from(selectedOptions);
    currentSelections[optionName] = value;

    return variants.any((variant) {
      final variantOptions = variant['selectedOptions'] as List? ?? [];
      final matches = currentSelections.entries.every((entry) {
        return variantOptions.any((variantOption) {
          return variantOption['name'] == entry.key &&
              variantOption['value'] == entry.value;
        });
      });
      return matches && variant['availableForSale'] == true;
    });
  }

  void updateSelectedVariant() {
    final variants = widget.product['variants']['nodes'] as List;
    final options = widget.product['options'] as List? ?? [];
    selectedVariantId = null;

    if (selectedOptions.length < options.length) {
      setState(() => selectedVariantId = null);
      return;
    }

    for (final variant in variants) {
      final variantOptions = variant['selectedOptions'] as List? ?? [];
      final matches = selectedOptions.entries.every((entry) {
        return variantOptions.any((variantOption) {
          return variantOption['name'] == entry.key &&
              variantOption['value'] == entry.value;
        });
      });

      if (matches && variant['availableForSale'] == true) {
        setState(() => selectedVariantId = variant['id']);
        return;
      }
    }

    setState(() => selectedVariantId = null);
  }

  Future<void> addToCart() async {
    final cartId = await widget.cartService.createCart(
      variantId: selectedVariantId!,
      quantity: 1,
    );

    // Cart ID ko save karein taaki Home page se Cart khul sake
    const secureStorage = FlutterSecureStorage();
    await secureStorage.write(key: 'shopify_cart_id', value: cartId);
    if (selectedVariantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select all product options.')),
      );
      return;
    }

    setState(() => isAddingToCart = true);

    try {
      final cartId = await widget.cartService.createCart(
        variantId: selectedVariantId!,
        quantity: 1,
      );
      if (!mounted) return;

      final cart = await widget.cartService.getCart(cartId);
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CartPage(
            cart: cart,
            cartService: widget.cartService,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => isAddingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productImages = widget.product['images']?['nodes'] as List? ?? [];
    final imageUrl = productImages.isNotEmpty
        ? productImages[selectedImageIndex]['url']
        : widget.product['featuredImage']?['url'];

    final priceText = selectedVariant != null
        ? '${selectedVariant!['price']['amount']} ${selectedVariant!['price']['currencyCode']}'
        : '${widget.product['priceRange']['minVariantPrice']['amount']} ${widget.product['priceRange']['minVariantPrice']['currencyCode']}';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Text(
          widget.product['title'] ?? 'Product Details',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
        ),
        actions: [
          IconButton(
            onPressed: toggleWishlist,
            icon: Icon(
              isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: isWishlisted ? Colors.redAccent : const Color(0xFF374151),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Gallery
            Container(
              color: const Color(0xFFF9FAFB),
              child: Stack(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 340,
                    child: productImages.isNotEmpty
                        ? PageView.builder(
                      itemCount: productImages.length,
                      controller: _pageController,
                      onPageChanged: (index) => setState(() => selectedImageIndex = index),
                      itemBuilder: (context, index) {
                        return InteractiveViewer(
                          minScale: 1,
                          maxScale: 4,
                          child: Image.network(
                            productImages[index]['url'].toString(),
                            fit: BoxFit.contain,
                          ),
                        );
                      },
                    )
                        : imageUrl != null
                        ? Image.network(imageUrl.toString(), fit: BoxFit.contain)
                        : const Center(child: Icon(Icons.image_outlined, size: 64, color: Colors.grey)),
                  ),
                  if (productImages.length > 1)
                    Positioned(
                      bottom: 12,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${selectedImageIndex + 1} / ${productImages.length}',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Thumbnails
            if (productImages.length > 1)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  scrollDirection: Axis.horizontal,
                  itemCount: productImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final isSelected = selectedImageIndex == index;
                    return GestureDetector(
                      onTap: () {
                        if (_pageController.hasClients) {
                          _pageController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      child: Container(
                        width: 60,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(
                            color: isSelected ? Colors.teal : Colors.grey.shade300,
                            width: isSelected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(productImages[index]['url'].toString(), fit: BoxFit.contain),
                        ),
                      ),
                    );
                  },
                ),
              ),

            // Title & Price
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                widget.product['title'] ?? '',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                  height: 1.25,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                priceText,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.teal,
                ),
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1, thickness: 6, color: Color(0xFFF3F4F6)),
            ),

            // Variant Options
            if ((widget.product['options'] as List? ?? []).isNotEmpty)
              ...((widget.product['options'] as List).map((option) {
                final optionName = option['name']?.toString() ?? 'Option';
                final values = (option['optionValues'] as List? ?? [])
                    .map((value) => value['name'].toString())
                    .toList();

                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        optionName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: values.map((value) {
                          final isSelected = selectedOptions[optionName] == value;
                          final isAvailable = isOptionAvailable(optionName, value);

                          return ChoiceChip(
                            label: Text(value),
                            selected: isSelected,
                            onSelected: isAvailable
                                ? (_) {
                              setState(() => selectedOptions[optionName] = value);
                              updateSelectedVariant();
                            }
                                : null,
                            selectedColor: Colors.teal,
                            backgroundColor: const Color(0xFFF3F4F6),
                            disabledColor: Colors.grey.shade200,
                            labelStyle: TextStyle(
                              color: !isAvailable
                                  ? Colors.grey
                                  : isSelected
                                  ? Colors.white
                                  : const Color(0xFF1F2937),
                              fontWeight: FontWeight.w600,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: isSelected ? Colors.teal : Colors.grey.shade300,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                );
              })),

            // Description
            if ((widget.product['description'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Product Description',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.product['description'] ?? '',
                      style: TextStyle(
                        fontSize: 14.5,
                        color: Colors.grey.shade700,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      // Sticky Bottom Bar
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 12,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Price', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    Text(
                      priceText,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: isAddingToCart ? null : addToCart,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: isAddingToCart
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                        : const Icon(Icons.shopping_bag_outlined, size: 20),
                    label: Text(
                      isAddingToCart ? 'Adding...' : 'Add to Cart',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}