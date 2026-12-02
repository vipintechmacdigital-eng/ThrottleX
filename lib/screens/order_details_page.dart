import 'package:flutter/material.dart';
import 'order_tracking_page.dart';

class OrderDetailsPage extends StatelessWidget {
  final Map<String, dynamic> order;

  const OrderDetailsPage({
    super.key,
    required this.order,
  });

  Map<String, dynamic> getMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  List<dynamic> getList(dynamic value) {
    if (value is List) return value;
    return [];
  }

  String formatMoney(dynamic value) {
    final money = getMap(value);
    if (money.isEmpty) return 'Not available';
    return '${money['amount'] ?? '0'} ${money['currencyCode'] ?? ''}';
  }

  String formatDate(String? date) {
    if (date == null) return 'Not available';
    final parsedDate = DateTime.tryParse(date);
    if (parsedDate == null) return 'Not available';
    return '${parsedDate.day}/${parsedDate.month}/${parsedDate.year}';
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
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
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _detailRow(String title, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              color: isBold ? const Color(0xFF111827) : Colors.grey.shade600,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              fontSize: isBold ? 15 : 14,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
                fontSize: isBold ? 16 : 14,
                color: isBold ? Colors.teal : const Color(0xFF1F2937),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalPrice = order['totalPrice'];
    final items = getList(getMap(order['lineItems'])['nodes']);
    final address = getMap(order['shippingAddress']);
    final fulfillments = getList(order['successfulFulfillments']);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Text(
          'Order ${order['name'] ?? ''}',
          style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _sectionCard(
              title: 'Order Summary',
              child: Column(
                children: [
                  _detailRow('Order Number', order['name']?.toString() ?? 'Order'),
                  _detailRow('Order Date', formatDate(order['processedAt']?.toString())),
                  _detailRow('Payment Status', order['financialStatus']?.toString() ?? 'Unknown'),
                  _detailRow('Fulfillment Status', order['fulfillmentStatus']?.toString() ?? 'Unknown'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            _sectionCard(
              title: 'Ordered Products (${items.length})',
              child: Column(
                children: items.map((item) {
                  final product = getMap(item);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product['title']?.toString() ?? 'Product',
                                style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF1F2937)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Qty: ${product['quantity'] ?? 0}',
                                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatMoney(product['discountedTotalPrice']),
                          style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),

            _sectionCard(
              title: 'Shipping Address',
              child: address.isEmpty
                  ? Text('Shipping address not available.', style: TextStyle(color: Colors.grey.shade600))
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${address['firstName'] ?? ''} ${address['lastName'] ?? ''}'.trim(),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      address['address1'],
                      address['address2'],
                      address['city'],
                      address['province'],
                      address['zip'],
                      address['country'],
                    ].where((v) => v != null && v.toString().isNotEmpty).join(', '),
                    style: TextStyle(color: Colors.grey.shade700, height: 1.45),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Phone: ${address['phone'] ?? 'Not available'}',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            _sectionCard(
              title: 'Price Details',
              child: Column(
                children: [
                  _detailRow('Subtotal', formatMoney(order['subtotalPrice'])),
                  _detailRow('Shipping', formatMoney(order['totalShippingPrice'])),
                  _detailRow('Tax', formatMoney(order['totalTax'])),
                  _detailRow('Refunded', formatMoney(order['totalRefunded'])),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1),
                  ),
                  _detailRow('Total', formatMoney(totalPrice), isBold: true),
                ],
              ),
            ),
            const SizedBox(height: 14),

            _sectionCard(
              title: 'Tracking Information',
              child: fulfillments.isEmpty
                  ? Text('Tracking information not available yet.', style: TextStyle(color: Colors.grey.shade600))
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: fulfillments.map((fulfillment) {
                  final tracking = getList(fulfillment['trackingInfo']);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Courier: ${fulfillment['trackingCompany'] ?? 'Not available'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      ...tracking.map((track) {
                        final info = getMap(track);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Tracking Number: ${info['number'] ?? 'Not available'}',
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        );
                      }),
                    ],
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => OrderTrackingPage(order: order)),
                  );
                },
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Track Order', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}