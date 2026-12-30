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
import 'all_products_page.dart';
import 'cart_page.dart';
import 'login_page.dart';
import 'orders_page.dart';
import 'product_page.dart';
import 'profile_page.dart';
import 'search_page.dart';
import 'signup_page.dart';
import 'wishlist_page.dart';

class _BannerSlide {
  final String tag;
  final String title;
  final String subtitle;
  final String cta;
  final String imageUrl;
  final List<Color> overlayColors;

  const _BannerSlide({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.imageUrl,
    required this.overlayColors,
  });
}

class _UspItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _UspItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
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
  final PageController _bannerController = PageController();

  int _currentTabIndex = 0;
  int _currentBannerIndex = 0;
  int _announcementIndex = 0;

  Timer? _bannerTimer;
  Timer? _announcementTimer;
  Timer? _dealTimer;
  Timer? _typewriterTimer;
  Duration _dealRemaining = const Duration(hours: 6, minutes: 42, seconds: 19);

  // Typewriter state ("Search for " stays static)
  final List<String> _searchKeywords = const [
    'Brake Pads',
    'Chain Kits',
    'Air Filters',
    'Engine Oil',
    'Clutch Plates',
    'Winter Gear',
  ];
  int _keywordIndex = 0;
  int _charIndex = 0;
  bool _isDeleting = false;
  String _typedKeyword = '';

  final List<String> _announcements = const [
    '🚚 FREE Shipping on prepaid orders above ₹999',
    '✅ 100% Genuine OEM Spare Parts — Tested & Verified',
    '🔥 Use code WELCOME10 for Flat 10% OFF on your first order',
  ];

  final List<_BannerSlide> _banners = const [
    _BannerSlide(
      tag: 'OEM QUALITY',
      title: 'Genuine Spare Parts\nDirect to Your Door',
      subtitle: '100% tested components built for peak performance.',
      cta: 'Shop Parts',
      imageUrl: 'https://images.unsplash.com/photo-1558981403-c5f9899a28bc?auto=format&fit=crop&w=1200&q=80',
      overlayColors: [Color(0xDD0F172A), Color(0x660F766E)],
    ),
    _BannerSlide(
      tag: 'FAST DISPATCH',
      title: 'Same-Day Dispatch\nAcross India',
      subtitle: 'Safe, shock-proof packaging with live tracking.',
      cta: 'Explore Deals',
      imageUrl: 'https://images.unsplash.com/photo-1568772585407-9361f9bf3a87?auto=format&fit=crop&w=1200&q=80',
      overlayColors: [Color(0xDD1E3A8A), Color(0x662563EB)],
    ),
    _BannerSlide(
      tag: 'WINTER SPECIAL',
      title: 'Winter Maintenance\n& Riding Essentials',
      subtitle: 'Keep your ride smooth & protected all season.',
      cta: 'View Winter',
      imageUrl: 'https://images.unsplash.com/photo-1558981806-ec527fa84c39?auto=format&fit=crop&w=1200&q=80',
      overlayColors: [Color(0xDD111827), Color(0x660D9488)],
    ),
    _BannerSlide(
      tag: 'MEGA SAVINGS',
      title: 'Up to 35% OFF\nTop Selling Kits',
      subtitle: 'Chain kits, brake shoes, filters & more.',
      cta: 'Grab Offer',
      imageUrl: 'https://images.unsplash.com/photo-1486262715619-67b85e0b08d3?auto=format&fit=crop&w=1200&q=80',
      overlayColors: [Color(0xDD7C2D12), Color(0x66EA580C)],
    ),
  ];

  final List<_UspItem> _usps = const [
    _UspItem(
      icon: Icons.verified_user_rounded,
      title: '100% Genuine',
      subtitle: 'Quality-tested OEM & spare parts',
      color: Color(0xFF0F766E),
    ),
    _UspItem(
      icon: Icons.local_shipping_rounded,
      title: 'Fast Dispatch',
      subtitle: 'Pan-India tracked delivery',
      color: Color(0xFF2563EB),
    ),
    _UspItem(
      icon: Icons.lock_outline_rounded,
      title: 'Secure Pay',
      subtitle: 'UPI, Cards & safe checkout',
      color: Color(0xFF7C3AED),
    ),
    _UspItem(
      icon: Icons.support_agent_rounded,
      title: 'Expert Support',
      subtitle: 'Easy returns & fitment help',
      color: Color(0xFFEA580C),
    ),
  ];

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

  // Multiple Home Sections (3–4 Featured Collections)
  List _homeCollectionSections = [];

  bool isLoadingProducts = true;
  bool isLoadingCollections = true;
  bool isOpeningCart = false;
  String? addingProductId;

  @override
  void initState() {
    super.initState();
    loadInitialData();
    _startBannerAutoSlide();
    _startAnnouncementAutoSlide();
    _startDealCountdown();
    _startTypewriter();
  }

  void _startTypewriter() {
    _typewriterTimer = Timer.periodic(const Duration(milliseconds: 110), (timer) {
      if (!mounted) return;
      final word = _searchKeywords[_keywordIndex];
      setState(() {
        if (!_isDeleting) {
          if (_charIndex < word.length) {
            _charIndex++;
            _typedKeyword = word.substring(0, _charIndex);
          } else {
            _isDeleting = true;
          }
        } else {
          if (_charIndex > 0) {
            _charIndex--;
            _typedKeyword = word.substring(0, _charIndex);
          } else {
            _isDeleting = false;
            _keywordIndex = (_keywordIndex + 1) % _searchKeywords.length;
          }
        }
      });
    });
  }

  void _startAnnouncementAutoSlide() {
    _announcementTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() {
        _announcementIndex = (_announcementIndex + 1) % _announcements.length;
      });
    });
  }

  void _startBannerAutoSlide() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_bannerController.hasClients && _currentTabIndex == 0) {
        final nextPage = (_currentBannerIndex + 1) % _banners.length;
        _bannerController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _startDealCountdown() {
    _dealTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_dealRemaining.inSeconds > 0) {
          _dealRemaining -= const Duration(seconds: 1);
        } else {
          _dealRemaining = const Duration(hours: 23, minutes: 59, seconds: 59);
        }
      });
    });
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '${h}h : ${m}m : ${s}s';
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _announcementTimer?.cancel();
    _dealTimer?.cancel();
    _typewriterTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> loadInitialData() async {
    await Future.wait([
      loadProducts(),
      loadCollectionsAndSections(),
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

  Future<void> loadCollectionsAndSections() async {
    setState(() => isLoadingCollections = true);
    try {
      final result = await shopifyService.getCollections();
      if (!mounted) return;

      setState(() => collections = result);

      // Load up to 4 collections for rich home page sections
      final targetCols = result.take(4).toList();
      final List loadedSections = [];

    for (final col in targetCols) {
    final id = col['id']?.toString();
    final title = col['title']?.toString() ?? 'Featured Collection';
    if (id != null && id.isNotEmpty) {
    final colProducts = await shopifyService.getCollectionProducts(id);
    if (colProducts.isNotEmpty) {
    loadedSections.add({
    'id': id,
    'title': title,
    'products': colProducts,
    });
    }
    }   
    }

    if (!mounted) return;
    setState(() {
    _homeCollectionSections = loadedSections;
    isLoadingCollections = false;
    });
    } catch (e) {
    debugPrint('Failed to load collections: $e');
    if (mounted) setState(() => isLoadingCollections = false);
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

      if (mounted) setState(() => isLoggedIn = true);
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
    return [address['address1'], address['city'], address['province'], address['zip']]
        .where((v) => v != null && v.toString().trim().isNotEmpty)
        .map((v) => v.toString().trim())
        .join(', ');
  }

  Future<void> logout({bool fromDrawer = false}) async {
    await secureStorage.delete(key: 'customer_access_token');
    await secureStorage.delete(key: 'customer_token_expiry');
    if (!mounted) return;
    if (fromDrawer) Navigator.pop(context);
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
      if (await imageFile.exists() && mounted) {
        setState(() => customerProfileImage = imageFile);
      }
    } catch (e) {
      debugPrint('Failed to load saved profile image: $e');
    }
  }

  Future<void> openCart() async {
    if (isOpeningCart) return;
    setState(() => isOpeningCart = true);
    Map<String, dynamic> cartData = {
      'lines': {'nodes': []},
      'cost': {'totalAmount': {'amount': '0', 'currencyCode': 'INR'}},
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
        builder: (_) => CartPage(cart: cartData, cartService: cartService),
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
          behavior: SnackBarBehavior.floating,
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

  void _openAllProductsPage({
    String title = 'All Products',
    String? collectionId,
    String initialSearch = '',
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AllProductsPage(
          pageTitle: title,
          initialCollectionId: collectionId,
          initialSearchQuery: initialSearch,
          allProducts: products,
          collections: collections,
          shopifyService: shopifyService,
          onOpenVariantSheet: _showVariantBottomSheet,
          onAddToCart: addVariantToCart,
          onOpenCart: openCart,
        ),
      ),
    );
  }

  void _openSearchPage() {
    final featured = _homeCollectionSections.isNotEmpty
        ? _homeCollectionSections.first
        : null;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SearchPage(
          allProducts: products,
          collections: collections,
          featuredProducts: (featured?['products'] as List?) ?? products.take(6).toList(),
          featuredTitle: featured?['title']?.toString() ?? 'Featured Collection',
          featuredCollectionId: featured?['id']?.toString(),
          shopifyService: shopifyService,
          onOpenVariantSheet: _showVariantBottomSheet,
          onAddToCart: addVariantToCart,
          onOpenAllProducts: _openAllProductsPage,
        ),
      ),
    );
  }

  void _navigateProtected(Widget page) {
    if (!isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first to continue')),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      ).then((_) {
        loadCustomerData();
        loadSavedProfileImage();
      });
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((_) {
      loadCustomerData();
      loadSavedProfileImage();
    });
  }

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
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () {
                  Navigator.pop(sheetContext);
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Set Current Location'),
                      content: TextField(
                        controller: locationController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Enter City or PIN Code (e.g. Dewas, 455001)',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            final text = locationController.text.trim();
                            if (text.isNotEmpty) {
                              await secureStorage.write(
                                  key: 'guest_delivery_address', value: text);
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
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.my_location_rounded, color: Colors.teal),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Use Current Location',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: Colors.teal),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Colors.teal),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _navigateProtected(const AddressesPage());
                      },
                      icon: const Icon(Icons.list_alt_rounded, size: 18),
                      label: const Text('Select Address'),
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
                      ),
                      icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                      label: const Text('Add Address'),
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

  void _showVariantBottomSheet(dynamic product) {
    final variants = product['variants']?['nodes'] as List? ?? [];
    if (variants.isEmpty) return;
    int selectedIndex = 0;
    for (int i = 0; i < variants.length; i++) {
      if (variants[i]['availableForSale'] != false) {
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final active = variants[selectedIndex];
            final price = double.tryParse(active['price']?['amount']?.toString() ?? '0') ?? 0.0;
            final currency = active['price']?['currencyCode']?.toString() ?? 'INR';
            final imgUrl = active['image']?['url']?.toString() ??
                product['featuredImage']?['url']?.toString();

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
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
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 66,
                            height: 66,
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
                                    fontSize: 15, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '₹${price.toStringAsFixed(0)} $currency',
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF0F766E)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: variants.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final v = variants[idx];
                          final isSelected = selectedIndex == idx;
                          final isAvail = v['availableForSale'] != false;
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: isSelected ? Colors.teal : Colors.grey.shade300,
                                width: isSelected ? 1.8 : 1,
                              ),
                            ),
                            tileColor: isSelected
                                ? Colors.teal.withValues(alpha: 0.08)
                                : Colors.white,
                            onTap: isAvail
                                ? () => setSheetState(() => selectedIndex = idx)
                                : null,
                            title: Text(
                              (v['title']?.toString() ?? 'Standard') == 'Default Title'
                                  ? 'Standard'
                                  : v['title'].toString(),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            trailing: Text(
                              isAvail ? '₹${v['price']?['amount'] ?? '0'}' : 'Out of stock',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isAvail ? const Color(0xFF111827) : Colors.red,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: quantity > 1
                                    ? () => setSheetState(() => quantity--)
                                    : null,
                              ),
                              Text('$quantity',
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () => setSheetState(() => quantity++),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isSheetAdding
                                  ? null
                                  : () async {
                                setSheetState(() => isSheetAdding = true);
                                await addVariantToCart(
                                  productId: product['id']?.toString() ?? '',
                                  productTitle:
                                  product['title']?.toString() ?? 'Product',
                                  variantId: active['id']?.toString() ?? '',
                                  quantity: quantity,
                                );
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F766E),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: Text(
                                isSheetAdding
                                    ? 'Adding...'
                                    : 'Add to Cart • ₹${(price * quantity).toStringAsFixed(0)}',
                                style: const TextStyle(fontWeight: FontWeight.w800),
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

  @override
  Widget build(BuildContext context) {
    final tabTitles = ['MYSPAREMARKET', 'Collections', 'New Arrivals', 'My Account'];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leadingWidth: 48,
        title: Row(
          children: [
            if (_currentTabIndex == 0)
              Container(
                padding: const EdgeInsets.all(6),
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F766E).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.settings_suggest_rounded,
                    color: Color(0xFF0F766E), size: 18),
              ),
            Text(
              tabTitles[_currentTabIndex],
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                fontSize: 17.5,
                color: Color(0xFF111827),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.favorite_border_rounded, color: Color(0xFF111827)),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const WishlistPage()),
            ),
          ),
          IconButton(
            icon: isOpeningCart
                ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal),
            )
                : const Icon(Icons.shopping_bag_outlined, color: Color(0xFF111827)),
            onPressed: openCart,
          ),
        ],
      ),
      drawer: _buildModernDrawer(),
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          _buildHomeTab(),
          _buildCollectionsTab(),
          _buildNewArrivalsTab(),
          _buildAccountTab(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) => setState(() => _currentTabIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF0F766E),
        unselectedItemColor: Colors.grey.shade500,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.grid_view_rounded), label: 'Collections'),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome_rounded), label: 'New Arrival'),
          BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: 'Account'),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final productOfTheDay = products.isNotEmpty ? products.first : null;

    return RefreshIndicator(
      color: Colors.teal,
      onRefresh: loadInitialData,
      child: CustomScrollView(
        slivers: [
          // 1. TOP ANNOUNCEMENT BAR
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              color: const Color(0xFF111827),
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 12),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: Text(
                  _announcements[_announcementIndex],
                  key: ValueKey(_announcementIndex),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ),

          // 2. DELIVERY ADDRESS BAR
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: InkWell(
                onTap: _showAddressBottomSheet,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.teal.withValues(alpha: 0.18)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_rounded, color: Colors.teal, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(currentAddressLabel,
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800)),
                            Text(currentAddressLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade600)),
                          ],
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.teal),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. TYPEWRITER SEARCH BAR (Opens SearchPage on tap)
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: GestureDetector(
                onTap: _openSearchPage,
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: Color(0xFF0F766E), size: 21),
                      const SizedBox(width: 10),
                      Expanded(
                        child: RichText(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          text: TextSpan(
                            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                            children: [
                              const TextSpan(
                                text: 'Search for ',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              TextSpan(
                                text: '$_typedKeyword|',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Icon(Icons.tune_rounded,
                          color: Color(0xFF0F766E), size: 19),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 4. IMAGE-WITH-TEXT 4-SLIDE HERO BANNER CAROUSEL
          SliverToBoxAdapter(
            child: Column(
              children: [
                SizedBox(
                  height: 192,
                  child: PageView.builder(
                    controller: _bannerController,
                    itemCount: _banners.length,
                    onPageChanged: (index) => setState(() => _currentBannerIndex = index),
                    itemBuilder: (context, index) {
                      final banner = _banners[index];
                      return GestureDetector(
                        onTap: () => _openAllProductsPage(title: banner.tag),
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(
                                  banner.imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: const Color(0xFF0F766E),
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: banner.overlayColors,
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.22),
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
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          height: 1.15,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        banner.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.92),
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Text(
                                          banner.cta,
                                          style: const TextStyle(
                                            color: Color(0xFF0F766E),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_banners.length, (i) {
                    final active = _currentBannerIndex == i;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active ? const Color(0xFF0F766E) : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),

          // 5. SHOP BY COLLECTION
          if (collections.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _buildSectionHeader(
                title: 'Shop by Collection',
                actionText: 'View All',
                onActionTap: () => setState(() => _currentTabIndex = 1),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 108,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: collections.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final col = collections[index];
                    final imgUrl = col['image']?['url']?.toString();
                    final title = col['title']?.toString() ?? '';
                    return GestureDetector(
                      onTap: () => _openAllProductsPage(
                        title: title,
                        collectionId: col['id']?.toString(),
                      ),
                      child: SizedBox(
                        width: 78,
                        child: Column(
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: imgUrl != null && imgUrl.isNotEmpty
                                    ? Image.network(imgUrl, fit: BoxFit.cover)
                                    : const Icon(Icons.category_outlined,
                                    color: Colors.teal),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 11.5, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],

          // 6. PRODUCT OF THE DAY
          if (productOfTheDay != null)
            SliverToBoxAdapter(child: _buildProductOfTheDaySection(productOfTheDay)),

          // 7. 3–4 FEATURED COLLECTION SECTIONS
          for (int s = 0; s < _homeCollectionSections.length; s++) ...[
            SliverToBoxAdapter(
              child: _buildSectionHeader(
                title: _homeCollectionSections[s]['title']?.toString() ?? 'Featured',
                actionText: 'See All',
                onActionTap: () => _openAllProductsPage(
                  title: _homeCollectionSections[s]['title']?.toString() ?? 'Products',
                  collectionId: _homeCollectionSections[s]['id']?.toString(),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 306,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: (_homeCollectionSections[s]['products'] as List).length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final prod = (_homeCollectionSections[s]['products'] as List)[idx];
                    return SizedBox(width: 170, child: _buildModernProductCard(prod));
                  },
                ),
              ),
            ),
            if (s == 1) SliverToBoxAdapter(child: _buildMidPagePromoBanner()),
          ],

          // 8. USP SECTION
          SliverToBoxAdapter(child: _buildUspSection()),

          // 9. EXPLORE ALL PRODUCTS CTA
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => _openAllProductsPage(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF111827),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.storefront_rounded, size: 20),
                  label: const Text(
                    'Explore All Products with Filters',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionText,
    required VoidCallback onActionTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF111827)),
            ),
          ),
          GestureDetector(
            onTap: onActionTap,
            child: Row(
              children: [
                Text(actionText,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F766E))),
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: Color(0xFF0F766E)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductOfTheDaySection(dynamic product) {
    final imgUrl = product['featuredImage']?['url']?.toString();
    final productId = product['id']?.toString() ?? '';
    final variants = product['variants']?['nodes'] as List? ?? [];
    final firstVariant = variants.isNotEmpty ? variants[0] : null;
    final price = double.tryParse(
      firstVariant?['price']?['amount']?.toString() ??
          product['priceRange']?['minVariantPrice']?['amount']?.toString() ??
          '0',
    ) ??
        0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFF111827), Color(0xFF1F2937)],
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '⚡ PRODUCT OF THE DAY',
                    style: TextStyle(
                        color: Colors.black,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900),
                  ),
                ),
                const Spacer(),
                Text(
                  _formatDuration(_dealRemaining),
                  style: const TextStyle(
                      color: Colors.tealAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 96,
                    height: 96,
                    color: Colors.white,
                    child: imgUrl != null && imgUrl.isNotEmpty
                        ? Image.network(imgUrl, fit: BoxFit.cover)
                        : const Icon(Icons.image_outlined),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product['title']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '₹${price.toStringAsFixed(0)}',
                        style: const TextStyle(
                            color: Colors.tealAccent,
                            fontSize: 18,
                            fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 34,
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            if (variants.length > 1) {
                              _showVariantBottomSheet(product);
                            } else if (firstVariant != null) {
                              addVariantToCart(
                                productId: productId,
                                productTitle:
                                product['title']?.toString() ?? 'Product',
                                variantId: firstVariant['id']?.toString() ?? '',
                                quantity: 1,
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF14B8A6),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Grab Deal Now',
                              style: TextStyle(fontWeight: FontWeight.w800)),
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
    );
  }

  Widget _buildMidPagePromoBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 2),
      child: GestureDetector(
        onTap: () => _openAllProductsPage(title: 'Mega Store Deals'),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF0F766E), Color(0xFF0284C7)],
            ),
          ),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SPARE PARTS MEGA STORE',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 6),
                    Text('Upgrade Performance with\nGenuine OEM Parts',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              Icon(Icons.build_circle_outlined, color: Colors.white, size: 46),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUspSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _usps.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.9,
        ),
        itemBuilder: (context, index) {
          final usp = _usps[index];
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Icon(usp.icon, color: usp.color, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(usp.title,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w800)),
                      Text(usp.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                          TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildModernProductCard(dynamic product) {
    final imgUrl = product['featuredImage']?['url']?.toString();
    final productId = product['id']?.toString() ?? '';
    final variants = product['variants']?['nodes'] as List? ?? [];
    final firstVariant = variants.isNotEmpty ? variants[0] : null;
    final price = double.tryParse(
      firstVariant?['price']?['amount']?.toString() ??
          product['priceRange']?['minVariantPrice']?['amount']?.toString() ??
          '0',
    ) ??
        0.0;
    final hasMultipleVariants = variants.length > 1;
    final variantLabel = hasMultipleVariants
        ? '${variants.length} Variants'
        : (firstVariant?['title'] != null &&
        firstVariant['title'].toString() != 'Default Title')
        ? firstVariant['title'].toString()
        : 'Standard';

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProductPage(product: product)),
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
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFFF9FAFB),
                  child: imgUrl != null && imgUrl.isNotEmpty
                      ? Image.network(imgUrl, fit: BoxFit.cover)
                      : const Icon(Icons.image_outlined, color: Colors.grey),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product['title']?.toString() ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.2)),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => _showVariantBottomSheet(product),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(variantLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11)),
                          ),
                          const Icon(Icons.keyboard_arrow_down_rounded,
                              size: 14, color: Color(0xFF0F766E)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('₹${price.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 34,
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
                            product['title']?.toString() ?? 'Product',
                            variantId: firstVariant['id']?.toString() ?? '',
                            quantity: 1,
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Add to Cart',
                          style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCollectionsTab() {
    if (isLoadingCollections) {
      return const Center(child: CircularProgressIndicator(color: Colors.teal));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: collections.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.9,
      ),
      itemBuilder: (context, i) {
        final col = collections[i];
        final img = col['image']?['url']?.toString();
        final title = col['title']?.toString() ?? 'Collection';
        return GestureDetector(
          onTap: () => _openAllProductsPage(
              title: title, collectionId: col['id']?.toString()),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(18)),
                    child: img != null && img.isNotEmpty
                        ? Image.network(img, width: double.infinity, fit: BoxFit.cover)
                        : const Icon(Icons.category_outlined,
                        size: 40, color: Colors.teal),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNewArrivalsTab() {
    if (isLoadingProducts) {
      return const Center(child: CircularProgressIndicator(color: Colors.teal));
    }
    final items = products.reversed.toList();
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.56,
      ),
      itemBuilder: (_, i) => _buildModernProductCard(items[i]),
    );
  }

  Widget _buildAccountTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
            ),
          ),
          child: isLoggedIn
              ? Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Colors.white,
                backgroundImage: customerProfileImage != null
                    ? FileImage(customerProfileImage!)
                    : (customerAvatarUrl != null && customerAvatarUrl!.isNotEmpty
                    ? NetworkImage(customerAvatarUrl!) as ImageProvider
                    : null),
                child: (customerProfileImage == null &&
                    (customerAvatarUrl == null || customerAvatarUrl!.isEmpty))
                    ? const Icon(Icons.person, color: Colors.teal, size: 30)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(customerName ?? 'MYSPAREMARKET User',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                    if (customerEmail != null)
                      Text(customerEmail!,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          )
              : Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    await Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const LoginPage()));
                    await loadCustomerData();
                  },
                  child: const Text('Login'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white)),
                  onPressed: () async {
                    await Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const SignupPage()));
                    await loadCustomerData();
                  },
                  child: const Text('Register'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ListTile(
          tileColor: Colors.white,
          leading: const Icon(Icons.receipt_long_rounded, color: Color(0xFF0F766E)),
          title: const Text('My Orders', style: TextStyle(fontWeight: FontWeight.w700)),
          onTap: () => _navigateProtected(const OrdersPage()),
        ),
        const SizedBox(height: 8),
        ListTile(
          tileColor: Colors.white,
          leading: const Icon(Icons.location_on_rounded, color: Color(0xFF0F766E)),
          title: const Text('My Addresses', style: TextStyle(fontWeight: FontWeight.w700)),
          onTap: () => _navigateProtected(const AddressesPage()),
        ),
        const SizedBox(height: 8),
        ListTile(
          tileColor: Colors.white,
          leading: const Icon(Icons.person_rounded, color: Color(0xFF0F766E)),
          title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.w700)),
          onTap: () => _navigateProtected(const ProfilePage()),
        ),
        if (isLoggedIn) ...[
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => logout(),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade50,
              foregroundColor: Colors.red.shade700,
              elevation: 0,
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
          ),
        ],
      ],
    );
  }

  Widget _buildModernDrawer() {
    return SafeArea(
      bottom: false,
      child: Drawer(
        backgroundColor: Colors.white,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                ),
              ),
              child: isLoggedIn
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(customerName ?? 'User',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                  TextButton.icon(
                    onPressed: () => logout(fromDrawer: true),
                    icon: const Icon(Icons.logout_rounded,
                        color: Colors.white, size: 18),
                    label: const Text('Logout',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              )
                  : Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await Navigator.push(context,
                            MaterialPageRoute(builder: (_) => const LoginPage()));
                        await loadCustomerData();
                      },
                      child: const Text('Login'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white)),
                      onPressed: () async {
                        Navigator.pop(context);
                        await Navigator.push(context,
                            MaterialPageRoute(builder: (_) => const SignupPage()));
                        await loadCustomerData();
                      },
                      child: const Text('Register'),
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.storefront_rounded, color: Color(0xFF0F766E)),
              title: const Text('All Products'),
              onTap: () {
                Navigator.pop(context);
                _openAllProductsPage();
              },
            ),
            ...collections.map((c) => ListTile(
              leading: const Icon(Icons.category_outlined, color: Color(0xFF0F766E)),
              title: Text(c['title']?.toString() ?? ''),
              onTap: () {
                Navigator.pop(context);
                _openAllProductsPage(
                  title: c['title']?.toString() ?? 'Collection',
                  collectionId: c['id']?.toString(),
                );
              },
            )),
            const Divider(),
            const ListTile(
              leading: Icon(Icons.privacy_tip_outlined, color: Color(0xFF0F766E)),
              title: Text('Privacy Policy'),
            ),
            const ListTile(
              leading: Icon(Icons.description_outlined, color: Color(0xFF0F766E)),
              title: Text('Terms & Conditions'),
            ),
            const ListTile(
              leading: Icon(Icons.support_agent_rounded, color: Color(0xFF0F766E)),
              title: Text('Contact Us'),
            ),
          ],
        ),
      ),
    );
  }
}