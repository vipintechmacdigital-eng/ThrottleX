import 'package:flutter/material.dart';
import '../services/shopify_service.dart';
import 'product_page.dart';

class AllProductsPage extends StatefulWidget {
  final String pageTitle;
  final String? initialCollectionId;
  final String initialSearchQuery;
  final List<dynamic> allProducts;
  final List<dynamic> collections;
  final ShopifyService shopifyService;
  final void Function(dynamic product) onOpenVariantSheet;
  final Future<void> Function({
  required String productId,
  required String productTitle,
  required String variantId,
  int quantity,
  }) onAddToCart;
  final VoidCallback onOpenCart;

  const AllProductsPage({
    super.key,
    required this.pageTitle,
    this.initialCollectionId,
    this.initialSearchQuery = '',
    required this.allProducts,
    required this.collections,
    required this.shopifyService,
    required this.onOpenVariantSheet,
    required this.onAddToCart,
    required this.onOpenCart,
  });

  @override
  State<AllProductsPage> createState() => _AllProductsPageState();
}

class _AllProductsPageState extends State<AllProductsPage> {
  late TextEditingController _searchController;
  List<dynamic> _sourceProducts = [];
  String? _selectedCollectionId;
  bool _isLoading = false;
  String? _addingProductId;

  String _sortBy = 'featured';
  bool _inStockOnly = false;
  double _maxPriceLimit = 10000;
  RangeValues _priceRange = const RangeValues(0, 10000);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialSearchQuery);
    _selectedCollectionId = widget.initialCollectionId;

    if (_selectedCollectionId != null) {
      _loadCollection(_selectedCollectionId!);
    } else {
      _sourceProducts = List<dynamic>.from(widget.allProducts);
      _recalculateMaxPrice();
    }
  }

  void _recalculateMaxPrice() {
    double maxVal = 500;
    for (final p in _sourceProducts) {
      final price = _extractPrice(p);
      if (price > maxVal) maxVal = price;
    }
    _maxPriceLimit = (maxVal / 100).ceil() * 100.0;
    _priceRange = RangeValues(0, _maxPriceLimit);
  }

  double _extractPrice(dynamic product) {
    if (product is! Map) return 0.0;
    final variantsNode = product['variants'];
    if (variantsNode is Map) {
      final nodes = variantsNode['nodes'];
      if (nodes is List && nodes.isNotEmpty) {
        final first = nodes.first;
        if (first is Map && first['price'] is Map && first['price']['amount'] != null) {
          return double.tryParse(first['price']['amount'].toString()) ?? 0.0;
        }
      }
    }
    final priceRange = product['priceRange'];
    if (priceRange is Map) {
      final minPrice = priceRange['minVariantPrice'];
      if (minPrice is Map && minPrice['amount'] != null) {
        return double.tryParse(minPrice['amount'].toString()) ?? 0.0;
      }
    }
    return 0.0;
  }

  bool _isProductAvailable(dynamic product) {
    if (product is! Map) return true;
    final variantsNode = product['variants'];
    if (variantsNode is Map && variantsNode['nodes'] is List) {
      final list = variantsNode['nodes'] as List;
      if (list.isEmpty) return true;
      return list.any((v) => v is Map && v['availableForSale'] != false);
    }
    return true;
  }

  Future<void> _loadCollection(String? collectionId) async {
    setState(() {
      _selectedCollectionId = collectionId;
      _isLoading = true;
    });
    try {
      if (collectionId == null) {
        _sourceProducts = List<dynamic>.from(widget.allProducts);
      } else {
        _sourceProducts = await widget.shopifyService.getCollectionProducts(collectionId);
      }
      _recalculateMaxPrice();
    } catch (e) {
      debugPrint('Failed loading collection: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<dynamic> get _filteredAndSorted {
    final query = _searchController.text.trim().toLowerCase();
    final list = _sourceProducts.where((p) {
      final title = (p['title'] ?? '').toString().toLowerCase();
      if (query.isNotEmpty && !title.contains(query)) return false;
      if (_inStockOnly && !_isProductAvailable(p)) return false;
      final price = _extractPrice(p);
      if (price < _priceRange.start || price > _priceRange.end) return false;
      return true;
    }).toList();

    switch (_sortBy) {
      case 'price_asc':
        list.sort((a, b) => _extractPrice(a).compareTo(_extractPrice(b)));
        break;
      case 'price_desc':
        list.sort((a, b) => _extractPrice(b).compareTo(_extractPrice(a)));
        break;
      case 'title_asc':
        list.sort((a, b) => (a['title'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo((b['title'] ?? '').toString().toLowerCase()));
        break;
      default:
        break;
    }
    return list;
  }

  void _showShopifyFilterSheet() {
    String tempSort = _sortBy;
    bool tempInStock = _inStockOnly;
    RangeValues tempRange = _priceRange;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter & Sort',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              tempSort = 'featured';
                              tempInStock = false;
                              tempRange = RangeValues(0, _maxPriceLimit);
                            });
                          },
                          child: const Text('Reset All',
                              style: TextStyle(color: Color(0xFF0F766E))),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),
                    const Text('Sort By',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _sortChip('Featured', 'featured', tempSort,
                                (val) => setSheetState(() => tempSort = val)),
                        _sortChip('Price: Low to High', 'price_asc', tempSort,
                                (val) => setSheetState(() => tempSort = val)),
                        _sortChip('Price: High to Low', 'price_desc', tempSort,
                                (val) => setSheetState(() => tempSort = val)),
                        _sortChip('Alphabetical (A-Z)', 'title_asc', tempSort,
                                (val) => setSheetState(() => tempSort = val)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF0F766E),
                      title: const Text('In Stock Only',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                      subtitle: const Text('Hide out of stock products',
                          style: TextStyle(fontSize: 12)),
                      value: tempInStock,
                      onChanged: (v) => setSheetState(() => tempInStock = v),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Price Range',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                        Text(
                          '₹${tempRange.start.round()} - ₹${tempRange.end.round()}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                      ],
                    ),
                    RangeSlider(
                      activeColor: const Color(0xFF0F766E),
                      inactiveColor: Colors.grey.shade200,
                      min: 0,
                      max: _maxPriceLimit,
                      values: tempRange,
                      onChanged: (values) => setSheetState(() => tempRange = values),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _sortBy = tempSort;
                            _inStockOnly = tempInStock;
                            _priceRange = tempRange;
                          });
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Apply Filters',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sortChip(
      String label, String value, String current, ValueChanged<String> onSelected) {
    final isSelected = current == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: const Color(0xFF0F766E).withValues(alpha: 0.15),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: isSelected ? const Color(0xFF0F766E) : const Color(0xFF374151),
      ),
      side: BorderSide(
        color: isSelected ? const Color(0xFF0F766E) : Colors.grey.shade300,
      ),
      onSelected: (_) => onSelected(value),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredAndSorted;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Text(
          widget.pageTitle,
          style: const TextStyle(
              fontWeight: FontWeight.w800, fontSize: 17, color: Color(0xFF111827)),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_bag_outlined, color: Color(0xFF111827)),
            onPressed: widget.onOpenCart,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search in products...',
                          prefixIcon: const Icon(Icons.search, color: Colors.teal),
                          filled: true,
                          fillColor: const Color(0xFFF3F4F6),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: _showShopifyFilterSheet,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF111827),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.tune_rounded, size: 18),
                        label: const Text('Filter',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (widget.collections.isNotEmpty)
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: const Text('All'),
                            selected: _selectedCollectionId == null,
                            selectedColor:
                            const Color(0xFF0F766E).withValues(alpha: 0.15),
                            onSelected: (_) => _loadCollection(null),
                          ),
                        ),
                        ...widget.collections.map((col) {
                          final id = col['id']?.toString();
                          final title = col['title']?.toString() ?? '';
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(title),
                              selected: _selectedCollectionId == id,
                              selectedColor:
                              const Color(0xFF0F766E).withValues(alpha: 0.15),
                              onSelected: (_) => _loadCollection(id),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Showing ${items.length} products',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade700),
                ),
                if (_inStockOnly || _sortBy != 'featured')
                  GestureDetector(
                    onTap: () => setState(() {
                      _inStockOnly = false;
                      _sortBy = 'featured';
                      _priceRange = RangeValues(0, _maxPriceLimit);
                    }),
                    child: const Text(
                      'Clear Filters',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F766E)),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Colors.teal))
                : items.isEmpty
                ? Center(
              child: Text(
                'No matching products found',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade700),
              ),
            )
                : GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: items.length,
              gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.55,
              ),
              itemBuilder: (context, index) {
                final product = items[index];
                final imgUrl =
                product['featuredImage']?['url']?.toString();
                final productId = product['id']?.toString() ?? '';
                final variants =
                    product['variants']?['nodes'] as List? ?? [];
                final firstVariant =
                variants.isNotEmpty ? variants[0] : null;
                final price = _extractPrice(product);
                final comparePrice = double.tryParse(
                  firstVariant?['compareAtPrice']?['amount']
                      ?.toString() ??
                      '',
                );
                final hasDiscount =
                    comparePrice != null && comparePrice > price;
                final discountPercent = hasDiscount
                    ? (((comparePrice - price) / comparePrice) * 100)
                    .round()
                    : 0;
                final hasMultipleVariants = variants.length > 1;
                final variantLabel = hasMultipleVariants
                    ? '${variants.length} Variants'
                    : (firstVariant?['title'] != null &&
                    firstVariant['title'].toString() !=
                        'Default Title')
                    ? firstVariant['title'].toString()
                    : 'Standard';

                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProductPage(product: product)),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius:
                                const BorderRadius.vertical(
                                    top: Radius.circular(17)),
                                child: Container(
                                  width: double.infinity,
                                  color: const Color(0xFFF9FAFB),
                                  child: imgUrl != null &&
                                      imgUrl.isNotEmpty
                                      ? Image.network(imgUrl,
                                      fit: BoxFit.cover)
                                      : const Icon(
                                      Icons.image_outlined,
                                      color: Colors.grey),
                                ),
                              ),
                              if (hasDiscount && discountPercent > 0)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF16A34A),
                                      borderRadius:
                                      BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      '$discountPercent% OFF',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                bottom: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white
                                        .withValues(alpha: 0.94),
                                    borderRadius:
                                    BorderRadius.circular(7),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.star_rounded,
                                          size: 13,
                                          color: Color(0xFFF59E0B)),
                                      const SizedBox(width: 2),
                                      Text(
                                        product['rating']
                                            ?.toString() ??
                                            '4.8',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding:
                          const EdgeInsets.fromLTRB(10, 8, 10, 10),
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                product['title']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12.8,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () => widget
                                    .onOpenVariantSheet(product),
                                borderRadius:
                                BorderRadius.circular(8),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F4F6),
                                    borderRadius:
                                    BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.grey.shade300),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          variantLabel,
                                          maxLines: 1,
                                          overflow:
                                          TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight:
                                              FontWeight.w600),
                                        ),
                                      ),
                                      const Icon(
                                          Icons
                                              .keyboard_arrow_down_rounded,
                                          size: 15,
                                          color: Color(0xFF0F766E)),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  Text(
                                    '₹${price.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900),
                                  ),
                                  if (hasDiscount) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      '₹${comparePrice.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade500,
                                        decoration: TextDecoration
                                            .lineThrough,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                height: 34,
                                child: ElevatedButton.icon(
                                  onPressed: _addingProductId ==
                                      productId
                                      ? null
                                      : () async {
                                    if (hasMultipleVariants) {
                                      widget.onOpenVariantSheet(
                                          product);
                                    } else if (firstVariant !=
                                        null) {
                                      setState(() =>
                                      _addingProductId =
                                          productId);
                                      await widget.onAddToCart(
                                        productId: productId,
                                        productTitle: product[
                                        'title']
                                            ?.toString() ??
                                            'Product',
                                        variantId:
                                        firstVariant['id']
                                            ?.toString() ??
                                            '',
                                        quantity: 1,
                                      );
                                      if (mounted) {
                                        setState(() =>
                                        _addingProductId =
                                        null);
                                      }
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                    const Color(0xFF0F766E),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                        BorderRadius.circular(10)),
                                  ),
                                  icon: _addingProductId == productId
                                      ? const SizedBox.shrink()
                                      : const Icon(
                                      Icons
                                          .add_shopping_cart_rounded,
                                      size: 14),
                                  label: _addingProductId == productId
                                      ? const SizedBox(
                                    height: 14,
                                    width: 14,
                                    child:
                                    CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                      : const Text(
                                    'Add to Cart',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight:
                                        FontWeight.w800),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}