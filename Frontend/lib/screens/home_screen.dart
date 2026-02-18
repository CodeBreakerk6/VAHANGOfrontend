import 'package:flutter/material.dart';
import 'package:driver_app/services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? user;
  bool isLoading = true;
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final result = await ApiService.getProfile();
    if (result['body'] != null) {
      setState(() {
        user = result['body'] as Map<String, dynamic>?;
        isLoading = false;
      });
    } else {
      setState(() {
        errorMessage = result['message'] as String? ?? 'Failed to load profile';
        isLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: Center(
        child: isLoading
            ? const CircularProgressIndicator()
            : errorMessage.isNotEmpty
                ? Text(errorMessage, style: const TextStyle(color: Colors.red))
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Welcome, ${user?['full_name'] ?? user?['phone_number'] ?? 'User'}!',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (user?['phone_number'] != null)
                        Text('Phone: ${user!['phone_number']}'),
                      if (user?['email'] != null && (user!['email'] as String).isNotEmpty)
                        Text('Email: ${user!['email']}'),
                      if (user?['role'] != null)
                        Text('Role: ${user!['role']}', style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                    ],
                  ),
      ),
    );
  }
}
