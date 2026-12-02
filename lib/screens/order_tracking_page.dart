import 'package:flutter/material.dart';

class OrderTrackingPage extends StatelessWidget {
  final Map<String, dynamic> order;

  const OrderTrackingPage({
    super.key,
    required this.order,
  });

  @override
  Widget build(BuildContext context) {
    final fulfillmentStatus = order['fulfillmentStatus']?.toString() ?? 'UNFULFILLED';
    final isFulfilled = fulfillmentStatus.toUpperCase() == 'FULFILLED';
    final isPartiallyFulfilled = fulfillmentStatus.toUpperCase() == 'PARTIALLY_FULFILLED';

    final steps = [
      {
        'title': 'Order Placed',
        'subtitle': 'Your order has been placed successfully.',
        'completed': true,
      },
      {
        'title': 'Order Confirmed',
        'subtitle': 'Seller has confirmed your order.',
        'completed': true,
      },
      {
        'title': 'Order Shipped',
        'subtitle': 'Your package has been handed over to courier.',
        'completed': isFulfilled || isPartiallyFulfilled,
      },
      {
        'title': 'Out for Delivery',
        'subtitle': 'Your order is on its way to your address.',
        'completed': false,
      },
      {
        'title': 'Delivered',
        'subtitle': 'Your order has been delivered.',
        'completed': false,
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Text(
          'Track Order',
          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827)),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order ${order['name'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Current Status',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.teal.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      fulfillmentStatus,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.teal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: ListView.builder(
                  itemCount: steps.length,
                  itemBuilder: (context, index) {
                    final step = steps[index];
                    final completed = step['completed'] as bool;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            Icon(
                              completed ? Icons.check_circle : Icons.radio_button_unchecked,
                              color: completed ? Colors.teal : Colors.grey.shade400,
                              size: 24,
                            ),
                            if (index != steps.length - 1)
                              Container(
                                width: 2,
                                height: 54,
                                color: completed ? Colors.teal : Colors.grey.shade300,
                              ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step['title'] as String,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: completed ? const Color(0xFF111827) : Colors.grey.shade500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  step['subtitle'] as String,
                                  style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}