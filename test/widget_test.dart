// test/widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starkite_admin/main.dart';

void main() {
  testWidgets('Starkite Admin app loads correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame
    await tester.pumpWidget(const StarkiteAdmin());

    // Verify that the app starts with the AuthWrapper
    expect(find.byType(AuthWrapper), findsOneWidget);
  });

  testWidgets('Login screen displays correctly', (WidgetTester tester) async {
    // Build our app
    await tester.pumpWidget(const StarkiteAdmin());

    // Since AuthWrapper shows LoginScreen when no user is logged in,
    // we should see the login screen elements
    expect(find.text('Starkite'), findsOneWidget);
    expect(find.text('Admin Portal'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}