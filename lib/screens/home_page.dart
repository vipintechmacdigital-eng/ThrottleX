import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import '../services/auth_service.dart';
import '../services/cart_service.dart';
import '../services/shopify_service.dart';
import 'add_address_page.dart';
import 'addresses_page.dart';
import 'cart_page.dart';
import 'login_page.dart';
import 'orders_page.dart';
import 'product_page.dart';
import 'profile_page.dart';
import 'signup_page.dart';
import 'wishlist_page.dart';

class _BannerItem {
  final String tag;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final IconData icon;

  const _BannerItem({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.icon,
  });
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ShopifyService shopifyService = ShopifyService();
  final AuthService authService = AuthService();
  final CartService cartService = CartService();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();
  final TextEditingController searchController = TextEditingController();
  final PageController _bannerController = PageController();
  int _currentBannerIndex = 0;
  Timer? _bannerTimer;

  bool isLoggedIn = false;
  String? customerAvatarUrl;
  String? customerName;
  String? customerEmail;
  File? customerProfileImage;
  String currentAddressLabel = 'Select Delivery Location';
  String currentAddressLine = 'Tap to choose current location or saved address';
  List<dynamic> savedAddresses = [];

  List<dynamic> products = [];
  List<dynamic> collections = [];
  List<dynamic> featuredCollectionProducts = [];
  String featuredCollectionTitle = 'Featured Collection';
  String? featuredCollectionId;

  String? selectedCollectionId;
  bool isLoadingProducts = true;
  bool isLoadingFeatured = true;
  bool isOpeningCart = false;
  String? addingProductId;

  final List<_BannerItem> _banners = const [
    _BannerItem(
      tag: 'TOP QUALITY',
      title: 'Genuine Spare Parts\nDirect to Your Door',
      subtitle: '100% tested & reliable parts for every need.',
      colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
      icon: Icons.verified_rounded,
    ),
    _BannerItem(
      tag: 'FAST DISPATCH',
      title: 'Quick Delivery\nAcross India',
      subtitle: 'Safe packaging with real-time order tracking.',
      colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
      icon: Icons.local_shipping_rounded,
    ),
    _BannerItem(
      tag: 'BEST DEALS',
      title: 'Save Big on\nFeatured Collections',
      subtitle: 'Explore best-selling items at great prices.',
      colors: [Color(0xFF7C2D12), Color(0xFFEA580C)],
      icon: Icons.local_offer_rounded,
    ),
  ];

  List<dynamic> get filteredProducts {
    final searchText = searchController.text.toLowerCase().trim();
    if (searchText.isEmpty) return products;

    return products.where((product) {
      final title = (product['title'] ?? '').toString().toLowerCase();
      return title.contains(searchText);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    loadInitialData();
    _startBannerAutoSlide();
  }

  void _startBannerAutoSlide() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_bannerController.hasClients) {
        final nextPage = (_currentBannerIndex + 1) % _banners.length;
        _bannerController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadInitialData() async {
    await Future.wait([
      loadProducts(),
      loadCollectionsAndFeatured(),
      loadCustomerData(),
      loadSavedProfileImage(),
    ]);
  }

  Future<void> loadProducts() async {
    setState(() => isLoadingProducts = true);
    try {
      final result = await shopifyService.getProducts();
      if (!mounted) return;
      setState(() {
        products = result;
        selectedCollectionId = null;
        isLoadingProducts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoadingProducts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load products: $e')),
      );
    }
  }

  Future<void> loadCollectionsAndFeatured() async {
    setState(() => isLoadingFeatured = true);
    try {
      final result = await shopifyService.getCollections();
      if (!mounted) return;

      setState(() {
        collections = result;
      });

      if (result.isNotEmpty) {

        dynamic targetCollection = result.first;
        for (final col in result) {
          final title = (col['title'] ?? '').toString().toLowerCase();
          if (title.contains('featured')) {
            targetCollection = col;
            break;
          }
        }

        final colId = targetCollection['id']?.toString();
        final colTitle = targetCollection['title']?.toString() ?? 'Featured Collection';

        if (colId != null && colId.isNotEmpty) {
          final colProducts = await shopifyService.getCollectionProducts(colId);
          if (!mounted) return;
          setState(() {
            featuredCollectionId = colId;
            featuredCollectionTitle = colTitle;
            featuredCollectionProducts = colProducts;
            isLoadingFeatured = false;
          });
          return;
        }
      }

      if (mounted) setState(() => isLoadingFeatured = false);
    } catch (e) {
      debugPrint('Failed to load collections: $e');
      if (mounted) setState(() => isLoadingFeatured = false);
    }
  }

  Future<void> loadCustomerData() async {
    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        final savedLoc = await secureStorage.read(key: 'guest_delivery_address');
        if (!mounted) return;
        setState(() {
          isLoggedIn = false;
          customerName = null;
          customerEmail = null;
          customerAvatarUrl = null;
          savedAddresses = [];
          if (savedLoc != null && savedLoc.isNotEmpty) {
            currentAddressLabel = 'Current Location';
            currentAddressLine = savedLoc;
          }
        });
        return;
      }

      if (mounted) {
        setState(() => isLoggedIn = true);
      }

      final customerData = await authService.getCustomer(
        customerAccessToken: accessToken,
      );
      if (!mounted) return;

      final addressesList = customerData['addresses']?['nodes'] as List? ?? [];
      final defaultAddr = customerData['defaultAddress'];

      String addrLabel = currentAddressLabel;
      String addrLine = currentAddressLine;

      if (defaultAddr != null && defaultAddr is Map) {
        addrLabel = 'Deliver to ${customerData['firstName'] ?? 'Home'}';
        addrLine = _formatAddressLine(defaultAddr);
      } else if (addressesList.isNotEmpty) {
        addrLabel = 'Deliver to ${customerData['firstName'] ?? 'Saved Address'}';
        addrLine = _formatAddressLine(addressesList.first);
      }

      setState(() {
        isLoggedIn = true;
        customerAvatarUrl = customerData['avatarUrl']?.toString();
        customerName = customerData['displayName']?.toString();
        customerEmail = customerData['email']?.toString();
        savedAddresses = addressesList;
        currentAddressLabel = addrLabel;
        currentAddressLine = addrLine;
      });
    } catch (e) {
      debugPrint('Failed to load customer data: $e');
    }
  }

  String _formatAddressLine(dynamic address) {
    if (address == null || address is! Map) return '';
    return [
      address['address1'],
      address['city'],
      address['province'],
      address['zip'],
    ]
        .where((v) => v != null && v.toString().trim().isNotEmpty)
        .map((v) => v.toString().trim())
        .join(', ');
  }

  Future<void> logout() async {
    await secureStorage.delete(key: 'customer_access_token');
    await secureStorage.delete(key: 'customer_token_expiry');
    if (!mounted) return;

    Navigator.pop(context);
    setState(() {
      isLoggedIn = false;
      customerName = null;
      customerEmail = null;
      customerAvatarUrl = null;
      customerProfileImage = null;
      savedAddresses = [];
      currentAddressLabel = 'Select Delivery Location';
      currentAddressLine = 'Tap to choose current location or saved address';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logged out successfully')),
    );
  }

  Future<void> loadSavedProfileImage() async {
    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) return;

      final directory = await getApplicationDocumentsDirectory();
      final imageFile = File('${directory.path}/profile_image.jpg');
      if (await imageFile.exists()) {
        if (!mounted) return;
        setState(() => customerProfileImage = imageFile);
      }
    } catch (e) {
      debugPrint('Failed to load saved profile image: $e');
    }
  }

  Future<void> loadCollectionProducts(String collectionId) async {
    setState(() {
      selectedCollectionId = collectionId;
      isLoadingProducts = true;
    });
    try {
      final result = await shopifyService.getCollectionProducts(collectionId);
      if (!mounted) return;
      setState(() {
        products = result;
        isLoadingProducts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoadingProducts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load collection products: $e')),
      );
    }
  }

  Future<void> openCart() async {
    if (isOpeningCart) return;
    setState(() => isOpeningCart = true);

    Map<String, dynamic> cartData = {
      'lines': {'nodes': []},
      'cost': {
        'totalAmount': {'amount': '0', 'currencyCode': 'INR'}
      },
      'checkoutUrl': '',
    };

    try {
      final cartId = await secureStorage.read(key: 'shopify_cart_id');
      if (cartId != null && cartId.isNotEmpty) {
        cartData = await cartService.getCart(cartId);
      }
    } catch (e) {
      debugPrint('Failed to load cart: $e');
    } finally {
      if (mounted) setState(() => isOpeningCart = false);
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CartPage(
          cart: cartData,
          cartService: cartService,
        ),
      ),
    );
  }

  Future<void> addVariantToCart({
    required String productId,
    required String productTitle,
    required String variantId,
    int quantity = 1,
  }) async {
    setState(() => addingProductId = productId);

    try {
      final cartId = await cartService.createCart(
        variantId: variantId,
        quantity: quantity,
      );

      await secureStorage.write(key: 'shopify_cart_id', value: cartId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$productTitle added to cart'),
          action: SnackBarAction(
            label: 'View Cart',
            textColor: Colors.tealAccent,
            onPressed: openCart,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add: $e')),
      );
    } finally {
      if (mounted) setState(() => addingProductId = null);
    }
  }

  // =========================================================================
  // 1. ADDRESS SELECTOR BOTTOM SHEET (Current Location, Select, Add Address)
  // =========================================================================
  void _showAddressBottomSheet() {
    final locationController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Choose Delivery Location',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 14),

              // Option 1: Use Current Location
              InkWell(
                onTap: () async {
                  Navigator.pop(sheetContext);
                  _showCurrentLocationDialog(locationController);
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.teal.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.teal.withOpacity(0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.my_location_rounded, color: Colors.teal, size: 22),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Use Current Location',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                                color: Colors.teal,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Set your current city or PIN code',
                              style: TextStyle(fontSize: 12, color: Color(0xFF4B5563)),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Colors.teal),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Saved Addresses Quick List (if logged in & available)
              if (isLoggedIn && savedAddresses.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'SAVED ADDRESSES',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 160),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: savedAddresses.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final addr = savedAddresses[index];
                      final line = _formatAddressLine(addr);
                      final name = addr['name']?.toString() ?? 'Saved Address';

                      return InkWell(
                        onTap: () {
                          setState(() {
                            currentAddressLabel = 'Deliver to $name';
                            currentAddressLine = line;
                          });
                          Navigator.pop(sheetContext);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_outlined, color: Color(0xFF374151), size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                        color: Color(0xFF111827),
                                      ),
                                    ),
                                    Text(
                                      line,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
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
                const SizedBox(height: 12),
              ],

              // Option 2 & 3: Select Address & Add New Address
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _navigateProtected(const AddressesPage());
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF111827),
                        side: BorderSide(color: Colors.grey.shade300),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.list_alt_rounded, size: 18, color: Colors.teal),
                      label: const Text(
                        'Select Address',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _navigateProtected(const AddAddressPage());
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                      label: const Text(
                        'Add Address',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCurrentLocationDialog(TextEditingController controller) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Set Current Location',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Enter City or PIN Code (e.g. Dewas, 455001)',
            filled: true,
            fillColor: const Color(0xFFF3F4F6),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                await secureStorage.write(key: 'guest_delivery_address', value: text);
                if (mounted) {
                  setState(() {
                    currentAddressLabel = 'Current Location';
                    currentAddressLine = text;
                  });
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 2. VARIANT SELECTOR BOTTOM SHEET (Select Variant & Add to Cart directly)
  // =========================================================================
  void _showVariantBottomSheet(dynamic product) {
    final variants = product['variants']?['nodes'] as List? ?? [];
    if (variants.isEmpty) return;

    int selectedIndex = 0;
    for (int i = 0; i < variants.length; i++) {
      if (variants[i]['availableForSale'] == true) {
        selectedIndex = i;
        break;
      }
    }
    int quantity = 1;
    bool isSheetAdding = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final activeVariant = variants[selectedIndex];
            final variantPrice = double.tryParse(
              activeVariant['price']?['amount']?.toString() ?? '0',
            ) ??
                0.0;
            final comparePriceStr =
            activeVariant['compareAtPrice']?['amount']?.toString();
            final comparePrice = double.tryParse(comparePriceStr ?? '');
            final currency =
                activeVariant['price']?['currencyCode']?.toString() ?? '';
            final imgUrl = activeVariant['image']?['url']?.toString() ??
                product['featuredImage']?['url']?.toString();

            final bool hasDiscount =
                comparePrice != null && comparePrice > variantPrice;
            final int discountPercent = hasDiscount
                ? (((comparePrice - variantPrice) / comparePrice) * 100).round()
                : 0;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Product Header in Sheet
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 68,
                            height: 68,
                            color: const Color(0xFFF3F4F6),
                            child: imgUrl != null && imgUrl.isNotEmpty
                                ? Image.network(imgUrl, fit: BoxFit.cover)
                                : const Icon(Icons.image_outlined, color: Colors.grey),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product['title']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Text(
                                    '${variantPrice.toStringAsFixed(0)} $currency',
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.teal,
                                    ),
                                  ),
                                  if (hasDiscount) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '${comparePrice.toStringAsFixed(0)} $currency',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade500,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '$discountPercent% OFF',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.green.shade700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded, color: Colors.grey),
                        ),
                      ],
                    ),

                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),

                    const Text(
                      'Select Variant',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // All Variants List
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: variants.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final v = variants[index];
                          final isSelected = selectedIndex == index;
                          final isAvailable = v['availableForSale'] != false;
                          final vPrice = v['price']?['amount']?.toString() ?? '0';
                          final vCompare = v['compareAtPrice']?['amount']?.toString();
                          final vTitle = v['title']?.toString() ?? 'Option ${index + 1}';

                          return InkWell(
                            onTap: isAvailable
                                ? () => setSheetState(() => selectedIndex = index)
                                : null,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: !isAvailable
                                    ? Colors.grey.shade100
                                    : isSelected
                                    ? Colors.teal.withOpacity(0.08)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.teal
                                      : Colors.grey.shade300,
                                  width: isSelected ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    color: !isAvailable
                                        ? Colors.grey
                                        : isSelected
                                        ? Colors.teal
                                        : Colors.grey.shade400,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      vTitle == 'Default Title' ? 'Standard' : vTitle,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: !isAvailable
                                            ? Colors.grey
                                            : const Color(0xFF1F2937),
                                      ),
                                    ),
                                  ),
                                  if (!isAvailable)
                                    Text(
                                      'Out of stock',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.red.shade400,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    )
                                  else
                                    Row(
                                      children: [
                                        if (vCompare != null &&
                                            (double.tryParse(vCompare) ?? 0) >
                                                (double.tryParse(vPrice) ?? 0)) ...[
                                          Text(
                                            '$vCompare $currency',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade500,
                                              decoration:
                                              TextDecoration.lineThrough,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Text(
                                          '$vPrice $currency',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: Color(0xFF111827),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Quantity Stepper + Add to Cart CTA
                    Row(
                      children: [
                        Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, size: 18),
                                onPressed: quantity > 1 && !isSheetAdding
                                    ? () => setSheetState(() => quantity--)
                                    : null,
                              ),
                              Text(
                                '$quantity',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add, size: 18),
                                onPressed: !isSheetAdding
                                    ? () => setSheetState(() => quantity++)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isSheetAdding ||
                                  activeVariant['availableForSale'] == false
                                  ? null
                                  : () async {
                                setSheetState(() => isSheetAdding = true);
                                await addVariantToCart(
                                  productId: product['id']?.toString() ?? '',
                                  productTitle:
                                  product['title']?.toString() ?? 'Product',
                                  variantId:
                                  activeVariant['id']?.toString() ?? '',
                                  quantity: quantity,
                                );
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.teal,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: isSheetAdding
                                  ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                                  : Text(
                                'Add to Cart • ${(variantPrice * quantity).toStringAsFixed(0)} $currency',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  void _navigateProtected(Widget page) {
    if (!isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first to continue')),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      ).then((_) {
        loadCustomerData();
        loadSavedProfileImage();
      });
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    ).then((_) {
      loadCustomerData();
      loadSavedProfileImage();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSearching = searchController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: true,
        title: const Text(
          'MYSPAREMARKET',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            fontSize: 18,
            color: Color(0xFF111827),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.favorite_border, color: Color(0xFF111827)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const WishlistPage()),
              );
            },
          ),
          IconButton(
            icon: isOpeningCart
                ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.teal,
              ),
            )
                : const Icon(Icons.shopping_bag_outlined, color: Color(0xFF111827)),
            onPressed: openCart,
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: _buildModernDrawer(),
      body: RefreshIndicator(
        color: Colors.teal,
        onRefresh: loadInitialData,
        child: CustomScrollView(
          slivers: [
            // 1. TOP ADDRESS BAR (Above Search Bar)
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: InkWell(
                  onTap: _showAddressBottomSheet,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.teal.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.teal.withOpacity(0.18)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: Colors.teal,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    currentAddressLabel,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF111827),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: Colors.teal,
                                  ),
                                ],
                              ),
                              Text(
                                currentAddressLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 2. SEARCH BAR
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: TextField(
                  controller: searchController,
                  onChanged: (value) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search spare parts, products...',
                    hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                    prefixIcon: const Icon(Icons.search, color: Colors.teal),
                    suffixIcon: isSearching
                        ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        searchController.clear();
                        setState(() {});
                      },
                    )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF3F4F6),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),

            if (!isSearching) ...[
              // 3. PROMO BANNER SLIDER
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    SizedBox(
                      height: 158,
                      child: PageView.builder(
                        controller: _bannerController,
                        itemCount: _banners.length,
                        onPageChanged: (index) {
                          setState(() => _currentBannerIndex = index);
                        },
                        itemBuilder: (context, index) {
                          final banner = _banners[index];
                          return Container(
                            margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                colors: banner.colors,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: banner.colors[0].withOpacity(0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.22),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          banner.tag,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        banner.title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        banner.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.9),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.18),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    banner.icon,
                                    color: Colors.white,
                                    size: 34,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_banners.length, (index) {
                        final isActive = _currentBannerIndex == index;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: isActive ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: isActive ? Colors.teal : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),

              // 4. SHOP BY COLLECTION
              if (collections.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Shop by Collection',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF111827),
                          ),
                        ),
                        if (selectedCollectionId != null)
                          GestureDetector(
                            onTap: loadProducts,
                            child: const Text(
                              'View All',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.teal,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 110,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: collections.length,
                      separatorBuilder: (context, index) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final collection = collections[index];
                        final isSelected =
                            selectedCollectionId == collection['id']?.toString();
                        final imgUrl = collection['image']?['url']?.toString();

                        return GestureDetector(
                          onTap: () =>
                              loadCollectionProducts(collection['id'].toString()),
                          child: SizedBox(
                            width: 82,
                            child: Column(
                              children: [
                                Container(
                                  width: 70,
                                  height: 70,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: isSelected
                                          ? Colors.teal
                                          : Colors.grey.shade200,
                                      width: isSelected ? 2 : 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.04),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: imgUrl != null && imgUrl.isNotEmpty
                                        ? Image.network(
                                      imgUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                      const Icon(
                                        Icons.category_outlined,
                                        color: Colors.teal,
                                      ),
                                    )
                                        : const Icon(
                                      Icons.category_outlined,
                                      color: Colors.teal,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  collection['title']?.toString() ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? Colors.teal
                                        : const Color(0xFF374151),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],

              // 5. FEATURED COLLECTION PRODUCTS SLIDER
              if (!isLoadingFeatured &&
                  featuredCollectionProducts.isNotEmpty &&
                  selectedCollectionId == null) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            featuredCollectionTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ),
                        if (featuredCollectionId != null)
                          GestureDetector(
                            onTap: () =>
                                loadCollectionProducts(featuredCollectionId!),
                            child: const Text(
                              'See All',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.teal,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 292,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: featuredCollectionProducts.length,
                      separatorBuilder: (context, index) =>
                      const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final product = featuredCollectionProducts[index];
                        return SizedBox(
                          width: 168,
                          child: _buildModernProductCard(product),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ],

            // 6. ALL PRODUCTS HEADER
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSearching
                          ? 'Search Results'
                          : selectedCollectionId == null
                          ? 'All Products'
                          : 'Collection Products',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                    Text(
                      '${filteredProducts.length} items',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),

            // 7. MODERN PRODUCTS GRID
            if (isLoadingProducts)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: Colors.teal)),
              )
            else if (filteredProducts.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_off_rounded,
                          size: 56, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        'No products found',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.55,
                  ),
                  delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                        _buildModernProductCard(filteredProducts[index]),
                    childCount: filteredProducts.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 3. MODERN PRODUCT CARD (Rating + Compare Price + Variant Popup + Add)
  // =========================================================================
  Widget _buildModernProductCard(dynamic product) {
    final imgUrl = product['featuredImage']?['url']?.toString();
    final productId = product['id']?.toString() ?? '';
    final variants = product['variants']?['nodes'] as List? ?? [];
    final firstVariant = variants.isNotEmpty ? variants[0] : null;

    final priceStr = firstVariant?['price']?['amount']?.toString() ??
        product['priceRange']?['minVariantPrice']?['amount']?.toString() ??
        '0';
    final currency = firstVariant?['price']?['currencyCode']?.toString() ??
        product['priceRange']?['minVariantPrice']?['currencyCode']?.toString() ??
        '';
    final comparePriceStr =
        firstVariant?['compareAtPrice']?['amount']?.toString() ??
            product['compareAtPriceRange']?['maxVariantPrice']?['amount']
                ?.toString();

    final double price = double.tryParse(priceStr) ?? 0.0;
    final double? comparePrice = double.tryParse(comparePriceStr ?? '');
    final bool hasDiscount = comparePrice != null && comparePrice > price;
    final int discountPercent = hasDiscount
        ? (((comparePrice - price) / comparePrice) * 100).round()
        : 0;

    final bool hasMultipleVariants = variants.length > 1;
    final String variantLabel = hasMultipleVariants
        ? '${variants.length} Variants'
        : (firstVariant?['title'] != null &&
        firstVariant['title'].toString() != 'Default Title')
        ? firstVariant['title'].toString()
        : 'Standard';

    // Rating value (Shopify metafield agar available ho, warna 4.8)
    final String ratingText =
        product['rating']?.toString() ?? '4.8';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ProductPage(product: product)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image + Discount Badge
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Container(
                      width: double.infinity,
                      color: const Color(0xFFF9FAFB),
                      child: imgUrl != null && imgUrl.isNotEmpty
                          ? Image.network(
                        imgUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                        const Icon(
                          Icons.image_not_supported_outlined,
                          color: Colors.grey,
                        ),
                      )
                          : const Icon(Icons.image_outlined, color: Colors.grey),
                    ),
                  ),
                  if (hasDiscount && discountPercent > 0)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          borderRadius: BorderRadius.circular(6),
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
                ],
              ),
            ),

            // Details Section
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rating Row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.amber.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded,
                                size: 13, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 2),
                            Text(
                              ratingText,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),

                  // Title
                  Text(
                    product['title']?.toString() ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F2937),
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Variant Selector Pill (Opens Bottom Sheet)
                  InkWell(
                    onTap: () => _showVariantBottomSheet(product),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              variantLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF374151),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 15,
                            color: Colors.teal,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Price + Compare Price + Add Button Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (hasDiscount)
                              Text(
                                '${comparePrice.toStringAsFixed(0)} $currency',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            Text(
                              '${price.toStringAsFixed(0)} $currency',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 32,
                        child: ElevatedButton(
                          onPressed: addingProductId == productId
                              ? null
                              : () {
                            if (hasMultipleVariants) {
                              _showVariantBottomSheet(product);
                            } else if (firstVariant != null) {
                              addVariantToCart(
                                productId: productId,
                                productTitle:
                                product['title']?.toString() ??
                                    'Product',
                                variantId:
                                firstVariant['id']?.toString() ?? '',
                                quantity: 1,
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          child: addingProductId == productId
                              ? const SizedBox(
                            height: 14,
                            width: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Text(
                            'Add',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 4. MODERN SAFE-AREA DRAWER
  // =========================================================================
  Widget _buildModernDrawer() {
    return SafeArea(
      bottom: false,
      child: Drawer(
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(24),
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
                gradient: LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: isLoggedIn
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border:
                          Border.all(color: Colors.white, width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white,
                          child: ClipOval(
                            child: customerProfileImage != null
                                ? Image.file(
                              customerProfileImage!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                            )
                                : customerAvatarUrl != null &&
                                customerAvatarUrl!.isNotEmpty
                                ? Image.network(
                              customerAvatarUrl!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error,
                                  stackTrace) =>
                              const Icon(
                                Icons.person,
                                size: 34,
                                color: Colors.teal,
                              ),
                            )
                                : const Icon(
                              Icons.person,
                              size: 34,
                              color: Colors.teal,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _navigateProtected(const ProfilePage());
                        },
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.18),
                        ),
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    customerName != null && customerName!.isNotEmpty
                        ? customerName!
                        : 'MYSPAREMARKET User',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (customerEmail != null &&
                      customerEmail!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      customerEmail!,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Welcome to\nMYSPAREMARKET',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Login or create an account to track orders & manage addresses.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const LoginPage(),
                              ),
                            );
                            if (!mounted) return;
                            await loadCustomerData();
                            await loadSavedProfileImage();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF0F766E),
                            elevation: 0,
                            padding:
                            const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Login',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const SignupPage(),
                              ),
                            );
                            if (!mounted) return;
                            await loadCustomerData();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(
                              color: Colors.white,
                              width: 1.5,
                            ),
                            padding:
                            const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Sign Up',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Menu List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 12, bottom: 8),
                    child: Text(
                      'MENU',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ),
                  _modernDrawerTile(
                    icon: Icons.home_rounded,
                    title: 'Home',
                    isActive: true,
                    onTap: () => Navigator.pop(context),
                  ),
                  _modernDrawerTile(
                    icon: Icons.favorite_rounded,
                    title: 'My Wishlist',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const WishlistPage(),
                        ),
                      );
                    },
                  ),
                  _modernDrawerTile(
                    icon: Icons.shopping_bag_rounded,
                    title: 'My Cart',
                    onTap: () {
                      Navigator.pop(context);
                      openCart();
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    child: Divider(height: 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 12, bottom: 8),
                    child: Text(
                      'ACCOUNT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ),
                  _modernDrawerTile(
                    icon: Icons.person_rounded,
                    title: 'My Profile',
                    onTap: () {
                      Navigator.pop(context);
                      _navigateProtected(const ProfilePage());
                    },
                  ),
                  _modernDrawerTile(
                    icon: Icons.location_on_rounded,
                    title: 'My Addresses',
                    onTap: () {
                      Navigator.pop(context);
                      _navigateProtected(const AddressesPage());
                    },
                  ),
                  _modernDrawerTile(
                    icon: Icons.receipt_long_rounded,
                    title: 'My Orders',
                    onTap: () {
                      Navigator.pop(context);
                      _navigateProtected(const OrdersPage());
                    },
                  ),
                ],
              ),
            ),

            if (isLoggedIn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: InkWell(
                  onTap: logout,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.logout_rounded,
                            color: Colors.red.shade600, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Logout',
                          style: TextStyle(
                            color: Colors.red.shade600,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _modernDrawerTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        tileColor: isActive ? Colors.teal.withOpacity(0.08) : Colors.transparent,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isActive ? Colors.teal : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 20,
            color: isActive ? Colors.white : const Color(0xFF374151),
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
            fontSize: 14.5,
            color: isActive ? Colors.teal.shade800 : const Color(0xFF1F2937),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: isActive ? Colors.teal : Colors.grey.shade400,
        ),
      ),
    );
  }
}