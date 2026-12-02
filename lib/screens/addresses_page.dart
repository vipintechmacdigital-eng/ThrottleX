import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/auth_service.dart';
import 'add_address_page.dart';

class AddressesPage extends StatefulWidget {
  const AddressesPage({super.key});

  @override
  State<AddressesPage> createState() => _AddressesPageState();
}

class _AddressesPageState extends State<AddressesPage> {
  final AuthService authService = AuthService();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  List<dynamic> addresses = [];
  String? defaultAddressId;
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadAddresses();
  }

  Future<void> loadAddresses() async {
    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Please login again.');
      }

      final customerData = await authService.getCustomer(customerAccessToken: accessToken);
      if (!mounted) return;

      setState(() {
        addresses = customerData['addresses']?['nodes'] as List? ?? [];
        defaultAddressId = customerData['defaultAddress']?['id']?.toString();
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

  Future<void> setDefaultAddress(String addressId) async {
    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Please login again.');
      }

      setState(() => isLoading = true);

      await authService.setDefaultCustomerAddress(
        customerAccessToken: accessToken,
        addressId: addressId,
      );

      await loadAddresses();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Default address updated successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update default address: $e')),
      );
    }
  }

  Future<void> deleteAddress(String addressId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Address?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text('Are you sure you want to delete this address? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Please login again.');
      }

      setState(() => isLoading = true);

      await authService.deleteCustomerAddress(
        customerAccessToken: accessToken,
        addressId: addressId,
      );

      await loadAddresses();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Address deleted successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete address: $e')),
      );
    }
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
          'My Addresses',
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
                loadAddresses();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : addresses.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.teal.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.location_off_outlined, size: 54, color: Colors.teal),
            ),
            const SizedBox(height: 16),
            const Text(
              'No addresses saved',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
            ),
            const SizedBox(height: 6),
            Text('Add your delivery address to checkout faster.', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      )
          : RefreshIndicator(
        color: Colors.teal,
        onRefresh: loadAddresses,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          itemCount: addresses.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final address = addresses[index];
            final addressId = address['id']?.toString();
            final isDefault = addressId == defaultAddressId;

            final formattedAddress = (address['formatted'] as List? ?? [])
                .map((e) => e.toString())
                .where((e) => e.isNotEmpty)
                .join(', ');

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDefault ? Colors.teal : Colors.grey.shade200,
                  width: isDefault ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          address['name'] ?? 'Delivery Address',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                      if (isDefault)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.teal.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Default',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.teal,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formattedAddress.isNotEmpty
                        ? formattedAddress
                        : [
                      address['address1'],
                      address['address2'],
                      address['city'],
                      address['province'],
                      address['zip'],
                      address['country'],
                    ]
                        .where((v) => v != null && v.toString().isNotEmpty)
                        .join(', '),
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700, height: 1.45),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Phone: ${address['phone'] ?? 'Not available'}',
                    style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                  ),
                  if (addressId != null) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (!isDefault)
                          TextButton(
                            onPressed: isLoading ? null : () => setDefaultAddress(addressId),
                            child: const Text('Set Default', style: TextStyle(color: Colors.teal)),
                          ),
                        TextButton.icon(
                          onPressed: isLoading
                              ? null
                              : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => AddAddressPage(
                                  address: Map<String, dynamic>.from(address),
                                ),
                              ),
                            );
                            if (!mounted) return;
                            loadAddresses();
                          },
                          icon: const Icon(Icons.edit_outlined, size: 17, color: Color(0xFF374151)),
                          label: const Text('Edit', style: TextStyle(color: Color(0xFF374151))),
                        ),
                        TextButton.icon(
                          onPressed: isLoading ? null : () => deleteAddress(addressId),
                          icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                          label: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddAddressPage()),
          );
          if (!mounted) return;
          loadAddresses();
        },
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Address', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}