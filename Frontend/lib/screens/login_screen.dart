import 'package:flutter/material.dart';
import 'package:driver_app/services/api_service.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController otpController = TextEditingController();
  bool isLoading = false;
  String errorMessage = '';
  bool otpSent = false;
  String _phoneNumber = '';
  String _role = 'rider';

  Future<void> requestOtp() async {
    final phone = phoneController.text.trim();
    if (phone.isEmpty) {
      setState(() {
        errorMessage = 'Please enter your phone number';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final result = await ApiService.requestOtp(phoneNumber: phone, role: _role);
      setState(() {
        isLoading = false;
        if (result['success'] == true) {
          otpSent = true;
          _phoneNumber = phone;
          errorMessage = '';
        } else {
          errorMessage = result['message'] as String? ?? 'Failed to send OTP';
        }
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = 'Could not connect to backend.\nError: $e';
      });
    }
  }

  Future<void> login() async {
    final otp = otpController.text.trim();
    if (otp.isEmpty) {
      setState(() {
        errorMessage = 'Please enter the OTP';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final result = await ApiService.login(
        phoneNumber: _phoneNumber,
        otp: otp,
      );
      setState(() {
        isLoading = false;
      });

      if (result['success'] == true) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      } else {
        setState(() {
          errorMessage = result['message'] as String? ?? 'Login failed';
        });
      }
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = 'Could not connect to backend.\nError: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!otpSent) ...[
              DropdownButtonFormField<String>(
                value: _role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(value: 'rider', child: Text('Rider')),
                  DropdownMenuItem(value: 'driver', child: Text('Driver')),
                ],
                onChanged: (v) => setState(() => _role = v ?? 'rider'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number (E.164, e.g. +919876543210)',
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: isLoading ? null : requestOtp,
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Send OTP'),
              ),
            ] else ...[
              Text('OTP sent to $_phoneNumber', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 12),
              TextField(
                controller: otpController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Enter OTP'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: isLoading ? null : login,
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Verify & Login'),
              ),
              TextButton(
                onPressed: () => setState(() {
                  otpSent = false;
                  otpController.clear();
                }),
                child: const Text('Change phone number'),
              ),
            ],
            const SizedBox(height: 10),
            if (errorMessage.isNotEmpty)
              Text(errorMessage, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                );
              },
              child: const Text('Don\'t have an account? Register'),
            ),
          ],
        ),
      ),
    );
  }
}
