import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../services/auth_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ImagePicker imagePicker = ImagePicker();
  final AuthService authService = AuthService();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  File? profileImage;
  Map<String, dynamic>? customer;

  bool isLoading = true;
  String? errorMessage;

  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();

  bool isEditing = false;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    loadCustomer();
    loadSavedProfileImage();
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  Future<void> showImageSourceDialog() async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined, color: Colors.teal),
                  title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(context);
                    pickAndSaveImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined, color: Colors.teal),
                  title: const Text('Take a Photo', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(context);
                    pickAndSaveImage(ImageSource.camera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> pickAndSaveImage(ImageSource source) async {
    try {
      final XFile? selectedImage = await imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (selectedImage == null) return;

      final directory = await getApplicationDocumentsDirectory();
      final imagePath = '${directory.path}/profile_image.jpg';
      final savedImage = await File(selectedImage.path).copy(imagePath);

      if (!mounted) return;
      setState(() => profileImage = savedImage);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to select image: $e')),
      );
    }
  }

  Future<void> loadCustomer() async {
    try {
      final accessToken = await secureStorage.read(key: 'customer_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Please login again.');
      }

      final customerData = await authService.getCustomer(customerAccessToken: accessToken);
      if (!mounted) return;

      setState(() {
        customer = customerData;
        firstNameController.text = customerData['firstName'] ?? '';
        lastNameController.text = customerData['lastName'] ?? '';
        phoneController.text = customerData['phone'] ?? '';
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

  Future<void> saveProfile() async {
    final firstName = firstNameController.text.trim();
    final lastName = lastNameController.text.trim();
    final phone = phoneController.text.trim();

    if (firstName.isEmpty || lastName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('First name and last name are required')),
      );
      return;
    }

    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter mobile number with country code. Example: +919876543210'),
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

      final updatedCustomer = await authService.updateCustomer(
        customerAccessToken: accessToken,
        firstName: firstName,
        lastName: lastName,
        phone: phone,
      );

      if (!mounted) return;

      setState(() {
        customer = updatedCustomer;
        isEditing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile update failed: $e')),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Future<void> loadSavedProfileImage() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final imageFile = File('${directory.path}/profile_image.jpg');
      if (await imageFile.exists()) {
        if (!mounted) return;
        setState(() => profileImage = imageFile);
      }
    } catch (e) {
      debugPrint('Failed to load profile image: $e');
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
          'My Profile',
          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827)),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => isEditing = !isEditing),
            icon: Icon(isEditing ? Icons.close : Icons.edit_outlined, size: 18, color: Colors.teal),
            label: Text(
              isEditing ? 'Cancel' : 'Edit',
              style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.w700),
            ),
          ),
        ],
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
                loadCustomer();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : _buildProfile(),
    );
  }

  Widget _buildProfile() {
    final name = customer?['displayName'] ?? 'Customer';
    final email = customer?['email'] ?? 'Not available';
    final phone = customer?['phone'] ?? 'Not available';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Avatar Header
          Center(
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.teal.withOpacity(0.3), width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 48,
                    backgroundColor: Colors.teal.withOpacity(0.1),
                    backgroundImage: profileImage != null ? FileImage(profileImage!) : null,
                    child: profileImage == null
                        ? const Icon(Icons.person, size: 50, color: Colors.teal)
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: InkWell(
                    onTap: showImageSourceDialog,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.teal,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name.toString(),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF111827)),
          ),
          const SizedBox(height: 4),
          Text(
            email.toString(),
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),

          if (isEditing)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('First Name'),
                  TextField(
                    controller: firstNameController,
                    decoration: _fieldDecoration('Enter first name'),
                  ),
                  const SizedBox(height: 16),
                  _fieldLabel('Last Name'),
                  TextField(
                    controller: lastNameController,
                    decoration: _fieldDecoration('Enter last name'),
                  ),
                  const SizedBox(height: 16),
                  _fieldLabel('Mobile Number'),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: _fieldDecoration('+919876543210'),
                  ),
                  const SizedBox(height: 16),
                  _fieldLabel('Email Address'),
                  TextField(
                    controller: TextEditingController(text: email.toString()),
                    readOnly: true,
                    decoration: _fieldDecoration('').copyWith(
                      suffixIcon: const Icon(Icons.lock_outline, size: 18),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isSaving ? null : saveProfile,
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
                          : const Text('Save Changes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  _infoTile(Icons.person_outline, 'Full Name', name.toString()),
                  const Divider(height: 1, indent: 56),
                  _infoTile(Icons.email_outlined, 'Email Address', email.toString()),
                  const Divider(height: 1, indent: 56),
                  _infoTile(Icons.phone_outlined, 'Mobile Number', phone.toString()),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF374151))),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String value) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.teal.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: Colors.teal, size: 20),
      ),
      title: Text(title, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
      ),
    );
  }
}