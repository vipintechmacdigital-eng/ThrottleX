import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/cart_service.dart';
import '../services/shopify_service.dart';
import 'checkout_page.dart';
import 'home_page.dart';
import 'product_page.dart';

class CartPage extends StatefulWidget {
  final Map<String, dynamic> cart;
  final CartService cartService;

  const CartPage({
    super.key,
    required this.cart,
    required this.cartService,
  });

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final ShopifyService _shopifyService = ShopifyService();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  late Map<String, dynamic> cart;
  bool isUpdating = false;

  // Featured Collection (Upsell)
  List<dynamic> _featuredProducts = [];
  String _featuredTitle = 'You May Also Like';
  bool _isLoadingFeatured = true;
  String? _addingProductId;

  @override
  void initState() {
    super.initState();
    cart = widget.cart;
    _loadFeaturedCollection();
  }

  Future<void> _loadFeaturedCollection() async {
    try {
      final cols = await _shopifyService.getCollections();
      if (cols.isNotEmpty) {
        dynamic target = cols.first;
        for (final c in cols) {
          final t = (c['title'] ?? '').toString().toLowerCase();
          if (t.contains('featured')) {
            target = c;
            break;
          }
        }
        final colId = target['id']?.toString();
        final colTitle = target['title']?.toString() ?? 'Featured Collection';
        if (colId != null && colId.isNotEmpty) {
          final prods = await _shopifyService.getCollectionProducts(colId);
          if (!mounted) return;
          setState(() {
            _featuredTitle = colTitle;
            _featuredProducts = prods;
            _isLoadingFeatured = false;
          });
          return;
        }
      }
      final fallback = await _shopifyService.getProducts();
      if (!mounted) return;
      setState(() {
        _featuredProducts = fallback.take(8).toList();
        _isLoadingFeatured = false;
      });
    } catch (e) {
      debugPrint('Failed loading featured in cart: $e');
      if (mounted) setState(() => _isLoadingFeatured = false);
    }
  }

  Future<void> updateQuantity(String lineId, int quantity) async {
    setState(() => isUpdating = true);
    try {
      final updatedCart = await widget.cartService.updateCartQuantity(
        lineId: lineId,
        quantity: quantity,
      );
      if (!mounted) return;
      setState(() => cart = updatedCart);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update quantity: $e')),
      );
    } finally {
      if (mounted) setState(() => isUpdating = false);
    }
  }

  Future<void> removeItem(String lineId) async {
    setState(() => isUpdating = true);
    try {
      final updatedCart = await widget.cartService.removeCartItem(lineId: lineId);
      if (!mounted) return;
      setState(() => cart = updatedCart);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove item: $e')),
      );
    } finally {
      if (mounted) setState(() => isUpdating = false);
    }
  }

  Future<void> _addFeaturedToCart(dynamic product) async {
    final productId = product['id']?.toString() ?? '';
    final variants = product['variants']?['nodes'] as List? ?? [];
    if (variants.isEmpty) return;
    final firstVariant = variants.first;
    final variantId = firstVariant['id']?.toString() ?? '';
    if (variantId.isEmpty) return;

    setState(() {
      _addingProductId = productId;
      isUpdating = true;
    });

    try {
      final cartId = await widget.cartService.createCart(
        variantId: variantId,
        quantity: 1,
      );
      await _secureStorage.write(key: 'shopify_cart_id', value: cartId);
      final refreshed = await widget.cartService.getCart(cartId);
      if (!mounted) return;
      setState(() => cart = refreshed);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product['title'] ?? 'Item'} added to cart'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF0F766E),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add item: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _addingProductId = null;
          isUpdating = false;
        });
      }
    }
  }

  double get _cartTotal {
    final raw = cart['cost']?['totalAmount']?['amount']?.toString() ?? '0';
    return double.tryParse(raw) ?? 0.0;
  }

  String get _currency =>
      cart['cost']?['totalAmount']?['currencyCode']?.toString() ?? 'INR';

  // Piecewise progress so the 3 circles sit at exact equal intervals:
  // 1/3 (₹1000), 2/3 (₹5000), 3/3 (₹10000)
  double _segmentFill(double total, double start, double end) {
    if (total <= start) return 0.0;
    if (total >= end) return 1.0;
    return (total - start) / (end - start);
  }

  double get _discountAmount {
    final t = _cartTotal;
    if (t >= 10000) return t * 0.20;
    if (t >= 5000) return t * 0.10;
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final lines = cart['lines']?['nodes'] as List? ?? [];
    final total = _cartTotal;
    final discount = _discountAmount;
    final finalPayable = (total - discount).clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleSpacing: 0,
        title: Text(
          'My Cart (${lines.length})',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17.5,
            color: Color(0xFF111827),
          ),
        ),
      ),
      body: lines.isEmpty
          ? _buildEmptyCart()
          : Column(
        children: [
          if (isUpdating)
            const LinearProgressIndicator(
              color: Color(0xFF0F766E),
              backgroundColor: Color(0xFFCCFBF1),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                // 1. REWARD THRESHOLD BAR (Line -> Circle -> Line -> Circle -> Line -> Circle)
                _buildThresholdBanner(total),
                const SizedBox(height: 16),

                // 2. MODERN CART ITEM CARDS
                ...List.generate(lines.length, (index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildModernCartItem(lines[index]),
                  );
                }),

                // 3. FEATURED COLLECTION UPSELL SLIDER
                if (!_isLoadingFeatured && _featuredProducts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _buildFeaturedUpsellSection(),
                ],
              ],
            ),
          ),

          // 4. BOTTOM CHECKOUT PANEL
          _buildBottomCheckoutPanel(total, discount, finalPayable),
        ],
      ),
    );
  }

  // =========================================================================
  // 1. THRESHOLD BANNER (₹1000 Free Ship | ₹5000 10% | ₹10000 20%)
  // =========================================================================
  Widget _buildThresholdBanner(double total) {
    final bool unlocked1 = total >= 1000;
    final bool unlocked2 = total >= 5000;
    final bool unlocked3 = total >= 10000;

    final String statusText;
    if (!unlocked1) {
      statusText =
      'Add ₹${(1000 - total).toStringAsFixed(0)} more to unlock Free Shipping';
    } else if (!unlocked2) {
      statusText =
      'Free Shipping unlocked! Add ₹${(5000 - total).toStringAsFixed(0)} more for 10% OFF';
    } else if (!unlocked3) {
      statusText =
      '10% OFF unlocked! Add ₹${(10000 - total).toStringAsFixed(0)} more for 20% OFF';
    } else {
      statusText = 'Awesome! You unlocked Free Shipping & 20% OFF 🎉';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF134E4A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F766E).withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.tealAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  unlocked3
                      ? Icons.celebration_rounded
                      : Icons.local_shipping_rounded,
                  color: Colors.tealAccent,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Exact Pattern: [Line] [Circle1] [Line] [Circle2] [Line] [Circle3]
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildProgressSegment(_segmentFill(total, 0, 1000)),
              _buildMilestoneCircle(
                icon: Icons.local_shipping_rounded,
                unlocked: unlocked1,
              ),
              _buildProgressSegment(_segmentFill(total, 1000, 5000)),
              _buildMilestoneCircle(
                icon: Icons.percent_rounded,
                unlocked: unlocked2,
              ),
              _buildProgressSegment(_segmentFill(total, 5000, 10000)),
              _buildMilestoneCircle(
                icon: Icons.workspace_premium_rounded,
                unlocked: unlocked3,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Matching labels aligned right under each circle
          Row(
            children: [
              const Expanded(child: SizedBox()),
              _buildMilestoneLabel('Free\nShipping', '₹1,000', unlocked1),
              const Expanded(child: SizedBox()),
              _buildMilestoneLabel('10%\nOFF', '₹5,000', unlocked2),
              const Expanded(child: SizedBox()),
              _buildMilestoneLabel('20%\nOFF', '₹10,000', unlocked3, alignEnd: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSegment(double fill) {
    return Expanded(
      child: Container(
        height: 5,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                width: constraints.maxWidth * fill.clamp(0.0, 1.0),
                height: 5,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2DD4BF), Color(0xFF34D399)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMilestoneCircle({
    required IconData icon,
    required bool unlocked,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: unlocked ? const Color(0xFF2DD4BF) : const Color(0xFF1E293B),
        border: Border.all(
          color: unlocked ? Colors.white : Colors.white.withValues(alpha: 0.4),
          width: unlocked ? 2 : 1.5,
        ),
        boxShadow: unlocked
            ? [
          BoxShadow(
            color: const Color(0xFF2DD4BF).withValues(alpha: 0.55),
            blurRadius: 8,
          ),
        ]
            : null,
      ),
      child: Icon(
        unlocked ? Icons.check_rounded : icon,
        size: 14,
        color: unlocked ? const Color(0xFF0F172A) : Colors.white70,
      ),
    );
  }

  Widget _buildMilestoneLabel(
      String title,
      String amount,
      bool unlocked, {
        bool alignEnd = false,
      }) {
    return SizedBox(
      width: 56,
      child: Column(
        crossAxisAlignment:
        alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: alignEnd ? TextAlign.right : TextAlign.center,
            style: TextStyle(
              color: unlocked ? Colors.tealAccent : Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            amount,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 2. MODERN CART ITEM CARD
  // =========================================================================
  Widget _buildModernCartItem(dynamic line) {
    final quantity = line['quantity'] as int;
    final merch = line['merchandise'] ?? {};
    final unitPrice =
        double.tryParse(merch['price']?['amount']?.toString() ?? '0') ?? 0.0;
    final itemTotal = (unitPrice * quantity).toStringAsFixed(0);
    final product = merch['product'] ?? {};
    final imgUrl =
        merch['image']?['url']?.toString() ?? product['featuredImage']?['url'];
    final variantTitle = merch['title']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Thumbnail
          Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: imgUrl != null && imgUrl.toString().isNotEmpty
                  ? Image.network(imgUrl.toString(), fit: BoxFit.cover)
                  : const Icon(Icons.image_outlined, color: Colors.grey),
            ),
          ),
          const SizedBox(width: 12),

          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        product['title']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF111827),
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: isUpdating ? null : () => removeItem(line['id']),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                          color: Colors.red.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
                if (variantTitle.isNotEmpty &&
                    variantTitle != 'Default Title') ...[
                  const SizedBox(height: 5),
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      variantTitle,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '₹$itemTotal',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                        if (quantity > 1)
                          Text(
                            '₹${unitPrice.toStringAsFixed(0)} each',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    // Sleek Quantity Stepper
                    Container(
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: isUpdating || quantity <= 1
                                ? null
                                : () =>
                                updateQuantity(line['id'], quantity - 1),
                            child: Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 9),
                              child: Icon(
                                Icons.remove_rounded,
                                size: 16,
                                color: quantity <= 1
                                    ? Colors.grey.shade400
                                    : const Color(0xFF111827),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '$quantity',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: isUpdating
                                ? null
                                : () =>
                                updateQuantity(line['id'], quantity + 1),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 9),
                              child: Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: Color(0xFF0F766E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 3. FEATURED COLLECTION UPSELL SECTION
  // =========================================================================
  Widget _buildFeaturedUpsellSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _featuredTitle,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF111827),
              ),
            ),
            Text(
              'Complete your order',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 238,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _featuredProducts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final p = _featuredProducts[index];
              final productId = p['id']?.toString() ?? '';
              final imgUrl = p['featuredImage']?['url']?.toString();
              final variants = (p['variants']?['nodes'] as List?) ?? const [];
              final String priceStr = variants.isNotEmpty
                  ? (variants.first['price']?['amount']?.toString() ?? '0')
                  : (p['priceRange']?['minVariantPrice']?['amount']?.toString() ?? '0');
              final price = double.tryParse(priceStr) ?? 0.0;
              final isAddingThis = _addingProductId == productId;

              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProductPage(product: p)),
                ),
                child: Container(
                  width: 152,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(15)),
                          child: Container(
                            width: double.infinity,
                            color: const Color(0xFFF3F4F6),
                            child: imgUrl != null && imgUrl.isNotEmpty
                                ? Image.network(imgUrl, fit: BoxFit.cover)
                                : const Icon(Icons.image_outlined,
                                color: Colors.grey),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(9),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p['title']?.toString() ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '₹${price.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(height: 7),
                            SizedBox(
                              width: double.infinity,
                              height: 30,
                              child: ElevatedButton(
                                onPressed:
                                isUpdating ? null : () => _addFeaturedToCart(p),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F766E),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: isAddingThis
                                    ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                    : const Text(
                                  '+ Add',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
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
    );
  }

  // =========================================================================
  // 4. BOTTOM CHECKOUT PANEL
  // =========================================================================
  Widget _buildBottomCheckoutPanel(
      double total, double discount, double finalPayable) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (discount > 0) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    total >= 10000
                        ? 'Reward Discount (20% OFF)'
                        : 'Reward Discount (10% OFF)',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF15803D),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '-₹${discount.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF15803D),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Estimated Total ($_currency)',
                  style: TextStyle(
                    fontSize: 14.5,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '₹${finalPayable.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: isUpdating
                    ? null
                    : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CheckoutPage(
                        checkoutUrl: cart['checkoutUrl'],
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: const Text(
                  'Proceed to Checkout',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCart() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_cart_outlined,
                size: 64,
                color: Colors.teal,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Your cart is empty',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Looks like you haven\'t added anything yet.',
              style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const HomePage()),
                        (route) => false,
                  );
                },
                child: const Text(
                  'Continue Shopping',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}