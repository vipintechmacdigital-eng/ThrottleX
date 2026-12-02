import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'screens/home_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MYSPAREMARKET',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        scaffoldBackgroundColor: const Color(0xFFF6F7F9),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

// Session check aur expired token cleanup karne wala widget
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  bool isChecking = true;

  @override
  void initState() {
    super.initState();
    checkLoginSession();
  }

  Future<void> checkLoginSession() async {
    try {
      // Saved customer token read karo
      final accessToken = await secureStorage.read(
        key: 'customer_access_token',
      );

      // Token expiry read karo
      final expiry = await secureStorage.read(
        key: 'customer_token_expiry',
      );

      bool hasValidSession = accessToken != null && accessToken.isNotEmpty;

      // Token ki expiry check karo
      if (hasValidSession) {
        final expiryDate = expiry == null ? null : DateTime.tryParse(expiry);

        hasValidSession =
            expiryDate != null && expiryDate.isAfter(DateTime.now().toUtc());
      }

      // Token invalid ya expired hai toh delete karo (taaki HomePage guest mode dikhaye)
      if (!hasValidSession) {
        await secureStorage.delete(key: 'customer_access_token');
        await secureStorage.delete(key: 'customer_token_expiry');
      }
    } catch (e) {
      debugPrint('Session check failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          isChecking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Session check hone tak loading show karo
    if (isChecking) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: Colors.teal),
        ),
      );
    }

    // Logged-in ho ya guest, dono case me direct Home Page dikhega
    return const HomePage();
  }
}