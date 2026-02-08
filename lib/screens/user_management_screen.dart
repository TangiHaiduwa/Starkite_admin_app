// lib/screens/user_management_screen.dart
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

class UserManagementScreen extends StatelessWidget {
  const UserManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Management'),
        centerTitle: false,
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Iconsax.people, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'User Management',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Manage customers and providers',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}