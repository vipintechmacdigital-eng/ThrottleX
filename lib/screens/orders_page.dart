import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/shopify_service.dart';
import 'order_details_page.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final ShopifyService shopifyService = ShopifyService();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  List<dynamic> orders = [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadOrders();
  }

  Future<void> loadOrders() async {
    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Please login again.');
      }

      final result = await shopifyService.getCustomerOrders(
        customerAccessToken: accessToken,
      );

      if (!mounted) return;
      setState(() {
        orders = result;
        isLoading = false;
        errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  String formatDate(String? date) {
    if (date == null) return 'Date unavailable';
    final parsedDate = DateTime.tryParse(date);
    if (parsedDate == null) return 'Date unavailable';
    return '${parsedDate.day}/${parsedDate.month}/${parsedDate.year}';
  }

  Widget _statusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget orderCard(Map<String, dynamic> order) {
    final totalPrice = order['totalPrice'] ?? {};
    final amount = totalPrice['amount'] ?? '0';
    final currency = totalPrice['currencyCode'] ?? '';
    final items = order['lineItems']?['nodes'] as List? ?? [];
    final financialStatus = order['financialStatus']?.toString() ?? 'Unknown';
    final fulfillmentStatus = order['fulfillmentStatus']?.toString() ?? 'Unknown';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => OrderDetailsPage(order: order)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    order['name']?.toString() ?? 'Order',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  Text(
                    '$amount$currency',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.teal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Ordered on ${formatDate(order['processedAt']?.toString())}',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _statusBadge(
                    financialStatus,
                    financialStatus.toUpperCase() == 'PAID' ? Colors.green : Colors.orange,
                  ),
                  _statusBadge(
                    fulfillmentStatus,
                    fulfillmentStatus.toUpperCase() == 'FULFILLED' ? Colors.teal : Colors.blueGrey,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              ...items.take(3).map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item['title']?.toString() ?? 'Product',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, color: Color(0xFF374151)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'x${item['quantity']}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                );
              }),
              if (items.length > 3)
                Text(
                  '+ ${items.length - 3} more items',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'View Details',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Colors.teal, fontSize: 13.5),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_ios, size: 12, color: Colors.teal),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Text(
          'My Orders',
          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827)),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : errorMessage != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(errorMessage!),
            const SizedBox(height: 15),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              onPressed: () {
                setState(() {
                  isLoading = true;
                  errorMessage = null;
                });
                loadOrders();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : orders.isEmpty
          ? RefreshIndicator(
        color: Colors.teal,
        onRefresh: loadOrders,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 160),
            Center(
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.teal.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.shopping_bag_outlined, size: 54, color: Colors.teal),
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text(
                'No orders yet',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Your completed orders will appear here.',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          ],
        ),
      )
          : RefreshIndicator(
        color: Colors.teal,
        onRefresh: loadOrders,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: orders.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final order = Map<String, dynamic>.from(orders[index]);
            return orderCard(order);
          },
        ),
      ),
    );
  }
}