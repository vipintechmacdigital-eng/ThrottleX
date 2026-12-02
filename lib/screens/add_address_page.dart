import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/auth_service.dart';

class AddAddressPage extends StatefulWidget {
  final Map<String, dynamic>? address;

  const AddAddressPage({
    super.key,
    this.address,
  });

  @override
  State<AddAddressPage> createState() => _AddAddressPageState();
}

class _AddAddressPageState extends State<AddAddressPage> {
  final AuthService authService = AuthService();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final phoneController = TextEditingController();
  final address1Controller = TextEditingController();
  final address2Controller = TextEditingController();
  final companyController = TextEditingController();
  final cityController = TextEditingController();
  final stateController = TextEditingController();
  final countryController = TextEditingController(text: 'India');
  final zipController = TextEditingController();

  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.address != null) {
      final address = widget.address!;
      firstNameController.text = address['firstName']?.toString() ?? '';
      lastNameController.text = address['lastName']?.toString() ?? '';
      phoneController.text = address['phone']?.toString() ?? '';
      address1Controller.text = address['address1']?.toString() ?? '';
      address2Controller.text = address['address2']?.toString() ?? '';
      companyController.text = address['company']?.toString() ?? '';
      cityController.text = address['city']?.toString() ?? '';
      stateController.text = address['province']?.toString() ?? '';
      countryController.text = address['country']?.toString() ?? 'India';
      zipController.text = address['zip']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    address1Controller.dispose();
    address2Controller.dispose();
    companyController.dispose();
    cityController.dispose();
    stateController.dispose();
    countryController.dispose();
    zipController.dispose();
    super.dispose();
  }

  Future<void> saveAddress() async {
    final firstName = firstNameController.text.trim();
    final lastName = lastNameController.text.trim();
    final phone = phoneController.text.trim();
    final address1 = address1Controller.text.trim();
    final address2 = address2Controller.text.trim();
    final company = companyController.text.trim();
    final city = cityController.text.trim();
    final state = stateController.text.trim();
    final country = countryController.text.trim();
    final zip = zipController.text.trim();

    if (firstName.isEmpty ||
        lastName.isEmpty ||
        phone.isEmpty ||
        address1.isEmpty ||
        city.isEmpty ||
        state.isEmpty ||
        country.isEmpty ||
        zip.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields.')),
      );
      return;
    }

    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter phone number with country code. Example: +919876543210'),
        ),
      );
      return;
    }

    setState(() => isSaving = true);

    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Please login again.');
      }

      if (widget.address == null) {
        await authService.createCustomerAddress(
          customerAccessToken: accessToken,
          firstName: firstName,
          lastName: lastName,
          phone: phone,
          address1: address1,
          address2: address2.isEmpty ? null : address2,
          company: company.isEmpty ? null : company,
          city: city,
          province: state,
          country: country,
          zip: zip,
        );
      } else {
        final addressId = widget.address!['id']?.toString();
        if (addressId == null || addressId.isEmpty) {
          throw Exception('Address ID not found');
        }

        await authService.updateCustomerAddress(
          customerAccessToken: accessToken,
          addressId: addressId,
          firstName: firstName,
          lastName: lastName,
          phone: phone,
          address1: address1,
          address2: address2.isEmpty ? null : address2,
          company: company.isEmpty ? null : company,
          city: city,
          province: state,
          country: country,
          zip: zip,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.address == null
                ? 'Address saved successfully!'
                : 'Address updated successfully!',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save address: $e')),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF374151),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
            filled: true,
            fillColor: const Color(0xFFF3F4F6),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.address != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Text(
          isEdit ? 'Edit Address' : 'Add New Address',
          style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Delivery Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      label: 'First Name *',
                      controller: firstNameController,
                      hint: 'First name',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: 'Last Name *',
                      controller: lastNameController,
                      hint: 'Last name',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildField(
                label: 'Mobile Number *',
                controller: phoneController,
                hint: '+919876543210',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              _buildField(
                label: 'Address Line 1 *',
                controller: address1Controller,
                hint: 'House number, Street',
              ),
              const SizedBox(height: 14),
              _buildField(
                label: 'Address Line 2 (Optional)',
                controller: address2Controller,
                hint: 'Apartment, Landmark',
              ),
              const SizedBox(height: 14),
              _buildField(
                label: 'Company (Optional)',
                controller: companyController,
                hint: 'Company name',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      label: 'City *',
                      controller: cityController,
                      hint: 'City',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: 'State *',
                      controller: stateController,
                      hint: 'State',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      label: 'Country *',
                      controller: countryController,
                      hint: 'India',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: 'PIN Code *',
                      controller: zipController,
                      hint: '455001',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: isSaving ? null : saveAddress,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: isSaving
                      ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                      : Text(
                    isEdit ? 'Update Address' : 'Save Address',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}