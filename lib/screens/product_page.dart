import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/cart_service.dart';
import '../services/shopify_service.dart';
import '../services/wishlist_service.dart';
import 'cart_page.dart';
import 'checkout_page.dart';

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
  static const String _recentStorageKey = 'recently_viewed_products_v1';
  static const String _cartIdStorageKey = 'shopify_cart_id';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final ShopifyService _shopifyService = ShopifyService();
  final WishlistService wishlistService = WishlistService();

  final PageController _pageController = PageController();
  final ScrollController _thumbScrollController = ScrollController();

  bool isAddingToCart = false;
  bool isBuyingNow = false;
  String? selectedVariantId;
  Map<String, String> selectedOptions = {};
  int selectedImageIndex = 0;
  bool isWishlisted = false;

  List<dynamic> _recentlyViewed = [];
  List<dynamic> _youMayAlsoLike = [];
  bool _isLoadingSuggestions = true;

  final List _dropdownSections = const [
  {
  'title': 'Fitment & Compatibility',
  'icon': Icons.build_circle_outlined,
  'content':
  'Engineered to match OEM mounting points and tolerances. Verify your model variant or year before installation for zero-modification fitment.',
  },
  {
  'title': 'Shipping & Dispatch',
  'icon': Icons.local_shipping_outlined,
  'content':
  'Orders are dispatched within 24–48 business hours with shock-proof packaging and real-time tracking across India. Prepaid orders above ₹999 qualify for free shipping.',
  },
  {
  'title': 'Warranty & Returns',
  'icon': Icons.verified_user_outlined,
  'content':
  'Eligible for 7-day replacement on transit damage or wrong part dispatch (clear unboxing video required). Manufacturing defects are covered under brand terms.',
  },
  {
  'title': 'Quality & Support',
  'icon': Icons.support_agent_outlined,
  'content':
  'Every batch undergoes visual and dimensional checks before dispatch. Need fitment help? Contact MYSPAREMARKET support with your product SKU.',
  },
  ];

  @override
  void initState() {
  super.initState();
  _initVariantSelection();
  loadWishlistStatus();
  _recordAndLoadRecentlyViewed();
  _loadRecommendations();
  }

  void _initVariantSelection() {
  final variants = (widget.product['variants']?['nodes'] as List?) ?? const [];
  if (variants.isNotEmpty) {
  dynamic firstAvailable = variants.first;
  for (final v in variants) {
  if (v['availableForSale'] == true) {
  firstAvailable = v;
  break;
  }
  }
  selectedVariantId = firstAvailable['id']?.toString();

  final variantOptions =
  (firstAvailable['selectedOptions'] as List?) ?? const [];
  for (final option in variantOptions) {
  selectedOptions[option['name'].toString()] =
  option['value'].toString();
  }
  }
  }

  @override
  void dispose() {
  _pageController.dispose();
  _thumbScrollController.dispose();
  super.dispose();
  }

  Future<void> loadWishlistStatus() async {
  final id = widget.product['id']?.toString() ?? '';
  if (id.isEmpty) return;
  final status = await wishlistService.isInWishlist(id);
  if (!mounted) return;
  setState(() => isWishlisted = status);
  }

  Future<void> toggleWishlist() async {
  final id = widget.product['id']?.toString() ?? '';
  if (id.isEmpty) return;

  if (isWishlisted) {
  await wishlistService.removeFromWishlist(id);
  } else {
  await wishlistService.addToWishlist(id);
  }
  if (!mounted) return;
  setState(() => isWishlisted = !isWishlisted);
  ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(
  content: Text(
  isWishlisted ? 'Added to wishlist' : 'Removed from wishlist',
  ),
  behavior: SnackBarBehavior.floating,
  ),
  );
  }

  Future<void> _recordAndLoadRecentlyViewed() async {
  try {
  final currentId = widget.product['id']?.toString() ?? '';
  final raw = await _secureStorage.read(key: _recentStorageKey);
  List<dynamic> stored = [];
  if (raw != null && raw.isNotEmpty) {
  final decoded = jsonDecode(raw);
  if (decoded is List) stored = List<dynamic>.from(decoded);
  }

  stored.removeWhere((item) => item['id']?.toString() == currentId);
  if (currentId.isNotEmpty) {
  stored.insert(0, _compactProductSnapshot(widget.product));
  }
  if (stored.length > 10) {
  stored = stored.sublist(0, 10);
  }

  await _secureStorage.write(
  key: _recentStorageKey,
  value: jsonEncode(stored),
  );

  if (!mounted) return;
  setState(() {
  _recentlyViewed = stored
      .where((item) => item['id']?.toString() != currentId)
      .toList();
  });
  } catch (e) {
  debugPrint('Recently viewed error: $e');
  }
  }

  Map<String, dynamic> _compactProductSnapshot(dynamic p) {
  return {
  'id': p['id'],
  'title': p['title'],
  'description': p['description'],
  'featuredImage': p['featuredImage'],
  'images': p['images'],
  'options': p['options'],
  'priceRange': p['priceRange'],
  'variants': p['variants'],
  };
  }

  Future<void> _loadRecommendations() async {
  try {
  final currentId = widget.product['id']?.toString() ?? '';
  final all = await _shopifyService.getProducts();
  final filtered =
  all.where((p) => p['id']?.toString() != currentId).take(8).toList();
  if (!mounted) return;
  setState(() {
  _youMayAlsoLike = filtered;
  _isLoadingSuggestions = false;
  });
  } catch (e) {
  debugPrint('Recommendations error: $e');
  if (mounted) setState(() => _isLoadingSuggestions = false);
  }
  }

  Map<String, dynamic>? get selectedVariant {
  final variants = (widget.product['variants']?['nodes'] as List?) ?? const [];
  for (final variant in variants) {
  if (variant['id'] == selectedVariantId) {
  return Map<String, dynamic>.from(variant);
  }
  }
  return null;
  }

  bool isOptionAvailable(String optionName, String value) {
  final variants = (widget.product['variants']?['nodes'] as List?) ?? const [];
  final currentSelections = Map<String, String>.from(selectedOptions);
  currentSelections[optionName] = value;

  return variants.any((variant) {
  final variantOptions = (variant['selectedOptions'] as List?) ?? const [];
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
  final variants = (widget.product['variants']?['nodes'] as List?) ?? const [];
  final options = (widget.product['options'] as List?) ?? const [];
  selectedVariantId = null;

  if (selectedOptions.length < options.length) {
  setState(() => selectedVariantId = null);
  return;
  }

  for (final variant in variants) {
  final variantOptions = (variant['selectedOptions'] as List?) ?? const [];
  final matches = selectedOptions.entries.every((entry) {
  return variantOptions.any((variantOption) {
  return variantOption['name'] == entry.key &&
  variantOption['value'] == entry.value;
  });
  });

  if (matches && variant['availableForSale'] == true) {
  setState(() => selectedVariantId = variant['id']?.toString());
  return;
  }
  }

  setState(() => selectedVariantId = null);
  }

  void _onMainImageChanged(int index) {
  setState(() => selectedImageIndex = index);
  if (_thumbScrollController.hasClients) {
  final targetOffset = (index * 76.0 - 90.0).clamp(
  0.0,
  _thumbScrollController.position.maxScrollExtent,
  );
  _thumbScrollController.animateTo(
  targetOffset,
  duration: const Duration(milliseconds: 220),
  curve: Curves.easeOut,
  );
  }
  }

  Future<void> addToCart({bool openCartAfter = true}) async {
  if (selectedVariantId == null || selectedVariantId!.isEmpty) {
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
  await _secureStorage.write(key: _cartIdStorageKey, value: cartId);

  if (!mounted) return;
  if (openCartAfter) {
  final cart = await widget.cartService.getCart(cartId);
  if (!mounted) return;
  Navigator.push(
  context,
  MaterialPageRoute(
  builder: (_) => CartPage(
  cart: cart,
  cartService: widget.cartService,
  ),
  ),
  );
  } else {
  ScaffoldMessenger.of(context).showSnackBar(
  const SnackBar(
  content: Text('Added to cart'),
  behavior: SnackBarBehavior.floating,
  ),
  );
  }
  } catch (e) {
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(content: Text(e.toString())),
  );
  } finally {
  if (mounted) setState(() => isAddingToCart = false);
  }
  }

  Future<void> buyNow() async {
  if (selectedVariantId == null || selectedVariantId!.isEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(
  const SnackBar(content: Text('Please select all product options.')),
  );
  return;
  }

  setState(() => isBuyingNow = true);
  try {
  final cartId = await widget.cartService.createCart(
  variantId: selectedVariantId!,
  quantity: 1,
  );
  await _secureStorage.write(key: _cartIdStorageKey, value: cartId);

  final cart = await widget.cartService.getCart(cartId);
  final checkoutUrl = cart['checkoutUrl']?.toString() ?? '';
  if (!mounted) return;

  if (checkoutUrl.isEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(
  const SnackBar(content: Text('Checkout URL unavailable.')),
  );
  return;
  }

  Navigator.push(
  context,
  MaterialPageRoute(
  builder: (_) => CheckoutPage(checkoutUrl: checkoutUrl),
  ),
  );
  } catch (e) {
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(content: Text('Buy Now failed: $e')),
  );
  } finally {
  if (mounted) setState(() => isBuyingNow = false);
  }
  }

  // =========================================================================
  // MODERN SHOPIFY VARIANT SELECTOR (Placed below Description Box)
  // =========================================================================
  Widget _buildModernVariantsSection() {
  final options = (widget.product['options'] as List?) ?? const [];
  final variants = (widget.product['variants']?['nodes'] as List?) ?? const [];

  final validOptions = options.where((opt) {
  final values = (opt['optionValues'] as List?) ?? const [];
  if (values.length == 1 &&
  values.first['name']?.toString() == 'Default Title') {
  return false;
  }
  return values.isNotEmpty;
  }).toList();

  if (validOptions.isEmpty && variants.length <= 1) {
  return const SizedBox.shrink();
  }

  return Padding(
  padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
  child: Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: Colors.grey.shade200),
  boxShadow: [
  BoxShadow(
  color: Colors.black.withValues(alpha: 0.03),
  blurRadius: 10,
  offset: const Offset(0, 4),
  ),
  ],
  ),
  child: validOptions.isNotEmpty
  ? Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: List.generate(validOptions.length, (optIndex) {
  final option = validOptions[optIndex];
  final optionName = option['name']?.toString() ?? 'Option';
  final selectedVal = selectedOptions[optionName];
  final values = ((option['optionValues'] as List?) ?? const [])
      .map((v) => v['name'].toString())
      .toList();

  return Padding(
  padding: EdgeInsets.only(
  bottom: optIndex < validOptions.length - 1 ? 16 : 0,
  ),
  child: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
  // Header Row: Option Name + Selected Value Pill
  Row(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  children: [
  Row(
  children: [
  Container(
  width: 4,
  height: 16,
  decoration: BoxDecoration(
  color: const Color(0xFF0F766E),
  borderRadius: BorderRadius.circular(4),
  ),
  ),
  const SizedBox(width: 8),
  Text(
  'Select $optionName',
  style: const TextStyle(
  fontSize: 14.5,
  fontWeight: FontWeight.w800,
  color: Color(0xFF111827),
  ),
  ),
  ],
  ),
  if (selectedVal != null && selectedVal.isNotEmpty)
  Container(
  padding: const EdgeInsets.symmetric(
  horizontal: 10, vertical: 4),
  decoration: BoxDecoration(
  color: const Color(0xFF0F766E)
      .withValues(alpha: 0.1),
  borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
  selectedVal,
  style: const TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w800,
  color: Color(0xFF0F766E),
  ),
  ),
  ),
  ],
  ),
  const SizedBox(height: 12),

  // Modern Variant Pills
  Wrap(
  spacing: 10,
  runSpacing: 10,
  children: values.map((value) {
  final isSelected = selectedVal == value;
  final isAvailable =
  isOptionAvailable(optionName, value);

  return GestureDetector(
  onTap: isAvailable
  ? () {
  setState(() {
  selectedOptions[optionName] = value;
  });
  updateSelectedVariant();
  }
      : null,
  child: AnimatedContainer(
  duration: const Duration(milliseconds: 180),
  curve: Curves.easeOut,
  padding: const EdgeInsets.symmetric(
  horizontal: 16, vertical: 10),
  decoration: BoxDecoration(
  color: !isAvailable
  ? const Color(0xFFF3F4F6)
      : isSelected
  ? const Color(0xFF0F766E)
      : Colors.white,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(
  color: !isAvailable
  ? Colors.grey.shade300
      : isSelected
  ? const Color(0xFF0F766E)
      : Colors.grey.shade300,
  width: isSelected ? 1.8 : 1.2,
  ),
  boxShadow: isSelected
  ? [
  BoxShadow(
  color: const Color(0xFF0F766E)
      .withValues(alpha: 0.25),
  blurRadius: 8,
  offset: const Offset(0, 3),
  ),
  ]
      : null,
  ),
  child: Row(
  mainAxisSize: MainAxisSize.min,
  children: [
  if (isSelected) ...[
  const Icon(
  Icons.check_circle_rounded,
  size: 15,
  color: Colors.white,
  ),
  const SizedBox(width: 6),
  ],
  Text(
  value,
  style: TextStyle(
  fontSize: 13.5,
  fontWeight: isSelected
  ? FontWeight.w800
      : FontWeight.w700,
  color: !isAvailable
  ? Colors.grey.shade400
      : isSelected
  ? Colors.white
      : const Color(0xFF1F2937),
  decoration: !isAvailable
  ? TextDecoration.lineThrough
      : null,
  ),
  ),
  ],
  ),
  ),
  );
  }).toList(),
  ),
  ],
  ),
  );
  }),
  )
      : Column(
  // Fallback if product has multiple variants without options array
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
  const Text(
  'Select Variant',
  style: TextStyle(
  fontSize: 14.5,
  fontWeight: FontWeight.w800,
  color: Color(0xFF111827),
  ),
  ),
  const SizedBox(height: 12),
  Wrap(
  spacing: 10,
  runSpacing: 10,
  children: variants.map((v) {
  final id = v['id']?.toString();
  final title = v['title']?.toString() ?? 'Option';
  final isSelected = selectedVariantId == id;
  final isAvailable = v['availableForSale'] != false;

  return GestureDetector(
  onTap: isAvailable
  ? () => setState(() => selectedVariantId = id)
      : null,
  child: AnimatedContainer(
  duration: const Duration(milliseconds: 180),
  padding: const EdgeInsets.symmetric(
  horizontal: 16, vertical: 10),
  decoration: BoxDecoration(
  color: !isAvailable
  ? const Color(0xFFF3F4F6)
      : isSelected
  ? const Color(0xFF0F766E)
      : Colors.white,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(
  color: isSelected
  ? const Color(0xFF0F766E)
      : Colors.grey.shade300,
  width: isSelected ? 1.8 : 1.2,
  ),
  ),
  child: Text(
  title,
  style: TextStyle(
  fontSize: 13.5,
  fontWeight: FontWeight.w700,
  color: !isAvailable
  ? Colors.grey.shade400
      : isSelected
  ? Colors.white
      : const Color(0xFF1F2937),
  decoration: !isAvailable
  ? TextDecoration.lineThrough
      : null,
  ),
  ),
  ),
  );
  }).toList(),
  ),
  ],
  ),
  ),
  );
  }

  @override
  Widget build(BuildContext context) {
  final rawImages = (widget.product['images']?['nodes'] as List?) ?? const [];
  final featuredUrl = widget.product['featuredImage']?['url']?.toString();

  final List<String> galleryUrls = [
  for (final img in rawImages)
  if (img is Map && img['url'] != null && img['url'].toString().isNotEmpty)
  img['url'].toString(),
  ];
  if (galleryUrls.isEmpty && featuredUrl != null && featuredUrl.isNotEmpty) {
  galleryUrls.add(featuredUrl);
  }

  final priceAmount = selectedVariant?['price']?['amount']?.toString() ??
  widget.product['priceRange']?['minVariantPrice']?['amount']?.toString() ??
  '0';
  final currencyCode =
  selectedVariant?['price']?['currencyCode']?.toString() ??
  widget.product['priceRange']?['minVariantPrice']?['currencyCode']
      ?.toString() ??
  'INR';
  final priceText = '₹$priceAmount $currencyCode';

  return Scaffold(
  backgroundColor: const Color(0xFFF6F7F9),
  appBar: AppBar(
  backgroundColor: Colors.white,
  elevation: 0,
  scrolledUnderElevation: 1,
  titleSpacing: 0,
  title: Text(
  widget.product['title']?.toString() ?? 'Product Details',
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  color: Color(0xFF111827),
  ),
  ),
  actions: [
  IconButton(
  onPressed: toggleWishlist,
  icon: Icon(
  isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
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
  // Main Image + Synced Horizontal Thumbnail Strip Below
  Container(
  color: Colors.white,
  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
  child: Column(
  children: [
  SizedBox(
  height: 330,
  width: double.infinity,
  child: Stack(
  children: [
  Container(
  decoration: BoxDecoration(
  color: const Color(0xFFF9FAFB),
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: Colors.grey.shade200),
  ),
  child: ClipRRect(
  borderRadius: BorderRadius.circular(17),
  child: galleryUrls.isNotEmpty
  ? PageView.builder(
  controller: _pageController,
  itemCount: galleryUrls.length,
  onPageChanged: _onMainImageChanged,
  itemBuilder: (context, index) {
  return InteractiveViewer(
  minScale: 1,
  maxScale: 4,
  child: Image.network(
  galleryUrls[index],
  fit: BoxFit.contain,
  errorBuilder: (_, _, _) =>
  const Center(
  child: Icon(
  Icons.broken_image_outlined,
  size: 52,
  color: Colors.grey,
  ),
  ),
  ),
  );
  },
  )
      : const Center(
  child: Icon(
  Icons.image_outlined,
  size: 64,
  color: Colors.grey,
  ),
  ),
  ),
  ),
  if (galleryUrls.length > 1)
  Positioned(
  bottom: 10,
  left: 10,
  child: Container(
  padding: const EdgeInsets.symmetric(
  horizontal: 9, vertical: 4),
  decoration: BoxDecoration(
  color: Colors.black.withValues(alpha: 0.65),
  borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
  '${selectedImageIndex + 1} / ${galleryUrls.length}',
  style: const TextStyle(
  color: Colors.white,
  fontSize: 11.5,
  fontWeight: FontWeight.w700,
  ),
  ),
  ),
  ),
  ],
  ),
  ),
  if (galleryUrls.length > 1) ...[
  const SizedBox(height: 10),
  SizedBox(
  height: 68,
  child: ListView.separated(
  controller: _thumbScrollController,
  scrollDirection: Axis.horizontal,
  itemCount: galleryUrls.length,
  separatorBuilder: (_, _) => const SizedBox(width: 8),
  itemBuilder: (context, index) {
  final isSelected = selectedImageIndex == index;
  return GestureDetector(
  onTap: () {
  setState(() => selectedImageIndex = index);
  if (_pageController.hasClients) {
  _pageController.animateToPage(
  index,
  duration: const Duration(milliseconds: 240),
  curve: Curves.easeInOut,
  );
  }
  },
  child: AnimatedContainer(
  duration: const Duration(milliseconds: 180),
  width: 68,
  height: 68,
  padding: const EdgeInsets.all(3),
  decoration: BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(
  color: isSelected
  ? const Color(0xFF0F766E)
      : Colors.grey.shade300,
  width: isSelected ? 2.2 : 1,
  ),
  ),
  child: ClipRRect(
  borderRadius: BorderRadius.circular(8),
  child: Image.network(
  galleryUrls[index],
  fit: BoxFit.cover,
  errorBuilder: (_, _, _) => const Icon(
  Icons.broken_image_outlined,
  size: 18,
  color: Colors.grey,
  ),
  ),
  ),
  ),
  );
  },
  ),
  ),
  ],
  ],
  ),
  ),

  // Title
  Container(
  width: double.infinity,
  color: Colors.white,
  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
  child: Text(
  widget.product['title']?.toString() ?? '',
  style: const TextStyle(
  fontSize: 21,
  fontWeight: FontWeight.w900,
  color: Color(0xFF111827),
  height: 1.22,
  letterSpacing: -0.2,
  ),
  ),
  ),

  // Price Block
  Container(
  width: double.infinity,
  color: Colors.white,
  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
  child: Row(
  children: [
  Text(
  priceText,
  style: const TextStyle(
  fontSize: 22,
  fontWeight: FontWeight.w900,
  color: Color(0xFF0F766E),
  ),
  ),
  const SizedBox(width: 10),
  Container(
  padding:
  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
  color: const Color(0xFFDCFCE7),
  borderRadius: BorderRadius.circular(6),
  ),
  child: const Text(
  'Incl. GST',
  style: TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w800,
  color: Color(0xFF15803D),
  ),
  ),
  ),
  ],
  ),
  ),

  // 4-Column USP Strip
  Container(
  color: Colors.white,
  padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
  child: const Row(
  children: [
  Expanded(
  child: _UspMiniTile(
  icon: Icons.verified_rounded,
  label: '100%\nGenuine',
  ),
  ),
  Expanded(
  child: _UspMiniTile(
  icon: Icons.local_shipping_outlined,
  label: 'Fast\nDispatch',
  ),
  ),
  Expanded(
  child: _UspMiniTile(
  icon: Icons.autorenew_rounded,
  label: 'Easy\nReturns',
  ),
  ),
  Expanded(
  child: _UspMiniTile(
  icon: Icons.lock_outline_rounded,
  label: 'Secure\nPay',
  ),
  ),
  ],
  ),
  ),

  const SizedBox(height: 10),

  // Description Box
  Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16),
  child: Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: Colors.grey.shade200),
  ),
  child: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
  const Row(
  children: [
  Icon(Icons.article_outlined,
  size: 18, color: Color(0xFF0F766E)),
  SizedBox(width: 8),
  Text(
  'Product Description',
  style: TextStyle(
  fontSize: 15.5,
  fontWeight: FontWeight.w800,
  color: Color(0xFF111827),
  ),
  ),
  ],
  ),
  const SizedBox(height: 10),
  Text(
  (widget.product['description'] ?? '').toString().isNotEmpty
  ? widget.product['description'].toString()
      : 'Genuine spare part built for reliable day-to-day performance and durability.',
  style: TextStyle(
  fontSize: 14,
  color: Colors.grey.shade700,
  height: 1.55,
  ),
  ),
  ],
  ),
  ),
  ),

  // Modern Shopify Variants Section (Below Description)
  _buildModernVariantsSection(),

  // Add to Cart + Buy Now + Wishlist Buttons
  Padding(
  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
  child: Column(
  children: [
  Row(
  children: [
  Expanded(
  child: SizedBox(
  height: 48,
  child: OutlinedButton.icon(
  onPressed: isAddingToCart
  ? null
      : () => addToCart(openCartAfter: false),
  style: OutlinedButton.styleFrom(
  foregroundColor: const Color(0xFF0F766E),
  side: const BorderSide(
  color: Color(0xFF0F766E), width: 1.5),
  shape: RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(13),
  ),
  ),
  icon: const Icon(Icons.add_shopping_cart_rounded,
  size: 18),
  label: Text(
  isAddingToCart ? 'Adding...' : 'Add to Cart',
  style: const TextStyle(fontWeight: FontWeight.w800),
  ),
  ),
  ),
  ),
  const SizedBox(width: 10),
  Expanded(
  child: SizedBox(
  height: 48,
  child: ElevatedButton.icon(
  onPressed: isBuyingNow ? null : buyNow,
  style: ElevatedButton.styleFrom(
  backgroundColor: const Color(0xFF111827),
  foregroundColor: Colors.white,
  elevation: 0,
  shape: RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(13),
  ),
  ),
  icon: isBuyingNow
  ? const SizedBox(
  width: 16,
  height: 16,
  child: CircularProgressIndicator(
  strokeWidth: 2,
  color: Colors.white,
  ),
  )
      : const Icon(Icons.flash_on_rounded, size: 18),
  label: Text(
  isBuyingNow ? 'Opening...' : 'Buy Now',
  style: const TextStyle(fontWeight: FontWeight.w800),
  ),
  ),
  ),
  ),
  ],
  ),
  const SizedBox(height: 10),
  SizedBox(
  width: double.infinity,
  height: 44,
  child: TextButton.icon(
  onPressed: toggleWishlist,
  style: TextButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: isWishlisted
  ? Colors.redAccent
      : const Color(0xFF111827),
  shape: RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(12),
  side: BorderSide(color: Colors.grey.shade300),
  ),
  ),
  icon: Icon(
  isWishlisted
  ? Icons.favorite_rounded
      : Icons.favorite_border_rounded,
  size: 19,
  ),
  label: Text(
  isWishlisted ? 'Saved in Wishlist' : 'Add to Wishlist',
  style: const TextStyle(fontWeight: FontWeight.w700),
  ),
  ),
  ),
  ],
  ),
  ),

  // 4 Expandable Dropdowns
  Padding(
  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
  child: Container(
  decoration: BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: Colors.grey.shade200),
  ),
  child: Column(
  children: List.generate(_dropdownSections.length, (index) {
  final section = _dropdownSections[index];
  return Column(
  children: [
  ExpansionTile(
  leading: Icon(
  section['icon'] as IconData,
  color: const Color(0xFF0F766E),
  size: 20,
  ),
  title: Text(
  section['title'] as String,
  style: const TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w800,
  color: Color(0xFF111827),
  ),
  ),
  childrenPadding:
  const EdgeInsets.fromLTRB(16, 0, 16, 14),
  children: [
  Text(
  section['content'] as String,
  style: TextStyle(
  fontSize: 13,
  color: Colors.grey.shade700,
  height: 1.5,
  ),
  ),
  ],
  ),
  if (index < _dropdownSections.length - 1)
  Divider(height: 1, color: Colors.grey.shade200),
  ],
  );
  }),
  ),
  ),
  ),

  // Recently Viewed
  if (_recentlyViewed.isNotEmpty)
  _buildRecommendationSlider(
  title: 'Recently Viewed',
  items: _recentlyViewed,
  ),

  // You May Also Like
  if (!_isLoadingSuggestions && _youMayAlsoLike.isNotEmpty)
  _buildRecommendationSlider(
  title: 'You May Also Like',
  items: _youMayAlsoLike,
  ),
  ],
  ),
  ),

  // Sticky Bottom Add to Cart Bar
  bottomNavigationBar: SafeArea(
  child: Container(
  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
  decoration: BoxDecoration(
  color: Colors.white,
  boxShadow: [
  BoxShadow(
  color: Colors.black.withValues(alpha: 0.08),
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
  Text(
  'Total Price',
  style:
  TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
  ),
  Text(
  priceText,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(
  fontSize: 17,
  fontWeight: FontWeight.w900,
  color: Color(0xFF111827),
  ),
  ),
  ],
  ),
  ),
  Expanded(
  flex: 3,
  child: SizedBox(
  height: 48,
  child: ElevatedButton.icon(
  onPressed: isAddingToCart
  ? null
      : () => addToCart(openCartAfter: true),
  style: ElevatedButton.styleFrom(
  backgroundColor: const Color(0xFF0F766E),
  foregroundColor: Colors.white,
  elevation: 0,
  shape: RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(13),
  ),
  ),
  icon: isAddingToCart
  ? const SizedBox(
  height: 18,
  width: 18,
  child: CircularProgressIndicator(
  strokeWidth: 2,
  color: Colors.white,
  ),
  )
      : const Icon(Icons.shopping_bag_outlined, size: 19),
  label: Text(
  isAddingToCart ? 'Adding...' : 'Add to Cart',
  style: const TextStyle(
  fontSize: 15, fontWeight: FontWeight.w800),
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

  Widget _buildRecommendationSlider({
  required String title,
  required List<dynamic> items,
  }) {
  return Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
  Padding(
  padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
  child: Text(
  title,
  style: const TextStyle(
  fontSize: 17.5,
  fontWeight: FontWeight.w900,
  color: Color(0xFF111827),
  ),
  ),
  ),
  SizedBox(
  height: 222,
  child: ListView.separated(
  padding: const EdgeInsets.symmetric(horizontal: 16),
  scrollDirection: Axis.horizontal,
  itemCount: items.length,
  separatorBuilder: (_, _) => const SizedBox(width: 12),
  itemBuilder: (context, index) {
  final item = items[index];
  final img = item['featuredImage']?['url']?.toString();
  final variants = (item['variants']?['nodes'] as List?) ?? const [];
  final String price = variants.isNotEmpty
  ? (variants.first['price']?['amount']?.toString() ?? '0')
      : (item['priceRange']?['minVariantPrice']?['amount']
      ?.toString() ??
  '0');

  return GestureDetector(
  onTap: () => Navigator.pushReplacement(
  context,
  MaterialPageRoute(builder: (_) => ProductPage(product: item)),
  ),
  child: Container(
  width: 154,
  decoration: BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: Colors.grey.shade200),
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
  child: img != null && img.isNotEmpty
  ? Image.network(img, fit: BoxFit.cover)
      : const Icon(Icons.image_outlined,
  color: Colors.grey),
  ),
  ),
  ),
  Padding(
  padding: const EdgeInsets.all(10),
  child: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
  Text(
  item['title']?.toString() ?? '',
  maxLines: 2,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(
  fontSize: 12.5,
  fontWeight: FontWeight.w700,
  height: 1.2,
  ),
  ),
  const SizedBox(height: 5),
  Text(
  '₹$price',
  style: const TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w900,
  color: Color(0xFF0F766E),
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
}

class _UspMiniTile extends StatelessWidget {
  final IconData icon;
  final String label;

  const _UspMiniTile({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: const Color(0xFF0F766E)),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}