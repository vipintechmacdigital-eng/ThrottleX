import 'package:flutter/material.dart';
import '../services/shopify_service.dart';
import 'product_page.dart';

class SearchPage extends StatefulWidget {
  final List<dynamic> allProducts;
  final List<dynamic> collections;
  final List<dynamic> featuredProducts;
  final String featuredTitle;
  final String? featuredCollectionId;
  final ShopifyService shopifyService;
  final void Function(dynamic product) onOpenVariantSheet;
  final Future<void> Function({
  required String productId,
  required String productTitle,
  required String variantId,
  int quantity,
  }) onAddToCart;
  final void Function({
  String title,
  String? collectionId,
  String initialSearch,
  }) onOpenAllProducts;

  const SearchPage({
    super.key,
    required this.allProducts,
    required this.collections,
    required this.featuredProducts,
    required this.featuredTitle,
    this.featuredCollectionId,
    required this.shopifyService,
    required this.onOpenVariantSheet,
    required this.onAddToCart,
    required this.onOpenAllProducts,
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<dynamic> get _searchResults {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return widget.allProducts.where((p) {
      final title = (p['title'] ?? '').toString().toLowerCase();
      return title.contains(q);
    }).toList();
  }

  double _extractPrice(dynamic product) {
    if (product is! Map) return 0.0;
    final variants = product['variants'];
    if (variants is Map && variants['nodes'] is List && (variants['nodes'] as List).isNotEmpty) {
      final first = (variants['nodes'] as List).first;
      if (first is Map && first['price'] is Map && first['price']['amount'] != null) {
        return double.tryParse(first['price']['amount'].toString()) ?? 0.0;
      }
    }
    final priceRange = product['priceRange'];
    if (priceRange is Map && priceRange['minVariantPrice'] is Map) {
      return double.tryParse(priceRange['minVariantPrice']['amount']?.toString() ?? '0') ?? 0.0;
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final results = _searchResults;
    final isTyping = _query.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            textInputAction: TextInputAction.search,
            onChanged: (val) => setState(() => _query = val),
            onSubmitted: (val) {
              if (val.trim().isNotEmpty) {
                widget.onOpenAllProducts(
                  title: 'Search: ${val.trim()}',
                  initialSearch: val.trim(),
                );
              }
            },
            decoration: InputDecoration(
              hintText: 'Search spare parts, accessories...',
              hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF0F766E)),
              suffixIcon: isTyping
                  ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _controller.clear();
                  setState(() => _query = '');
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
      body: isTyping
          ? _buildLiveSearchResults(results)
          : ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // 1. Main Collection Keywords
          const Text(
            'Popular Collections',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.collections.isNotEmpty
                ? widget.collections.map((col) {
              final title = col['title']?.toString() ?? '';
              return ActionChip(
                avatar: const Icon(
                  Icons.trending_up_rounded,
                  size: 15,
                  color: Color(0xFF0F766E),
                ),
                label: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF1F2937),
                  ),
                ),
                backgroundColor: Colors.white,
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onPressed: () {
                  widget.onOpenAllProducts(
                    title: title,
                    collectionId: col['id']?.toString(),
                  );
                },
              );
            }).toList()
                : ['Brake Pads', 'Chain Kit', 'Air Filter', 'Engine Oil', 'Clutch Plate']
                .map((kw) => ActionChip(
              label: Text(kw),
              backgroundColor: Colors.white,
              onPressed: () {
                _controller.text = kw;
                setState(() => _query = kw);
              },
            ))
                .toList(),
          ),

          const SizedBox(height: 24),

          // 2. Featured Collection Horizontal Slider
          if (widget.featuredProducts.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.featuredTitle,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                  ),
                ),
                GestureDetector(
                  onTap: () => widget.onOpenAllProducts(
                    title: widget.featuredTitle,
                    collectionId: widget.featuredCollectionId,
                  ),
                  child: const Text(
                    'See All',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 228,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.featuredProducts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final p = widget.featuredProducts[index];
                  final img = p['featuredImage']?['url']?.toString();
                  final price = _extractPrice(p);

                  return GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ProductPage(product: p)),
                    ),
                    child: Container(
                      width: 148,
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
                                  p['title']?.toString() ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${price.toStringAsFixed(0)}',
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
            const SizedBox(height: 24),
          ],

          // 3. View All Products Option Card
          InkWell(
            onTap: () => widget.onOpenAllProducts(title: 'All Products'),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.storefront_rounded, color: Colors.tealAccent, size: 28),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Browse All Products',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Use price, stock & sorting filters',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveSearchResults(List<dynamic> results) {
    if (results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, size: 54, color: Colors.grey.shade400),
            const SizedBox(height: 10),
            Text(
              'No results for "$_query"',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final p = results[index];
        final img = p['featuredImage']?['url']?.toString();
        final price = _extractPrice(p);

        return ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 50,
              height: 50,
              color: const Color(0xFFF3F4F6),
              child: img != null && img.isNotEmpty
                  ? Image.network(img, fit: BoxFit.cover)
                  : const Icon(Icons.image_outlined, color: Colors.grey),
            ),
          ),
          title: Text(
            p['title']?.toString() ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Text(
            '₹${price.toStringAsFixed(0)}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F766E),
            ),
          ),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ProductPage(product: p)),
          ),
        );
      },
    );
  }
}