// lib/screens/revenue_screen.dart
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

class RevenueScreen extends StatelessWidget {
  const RevenueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Revenue'),
        centerTitle: false,
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Iconsax.wallet_3, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'Revenue Dashboard',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Track earnings and financial reports',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}