import 'package:blink_android/screens/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('recovery shows a real email entry form, not a demo action', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ForgotPasswordScreen()));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Reset your password'), findsOneWidget);
    expect(find.text('Email recovery code'), findsOneWidget);
    expect(find.text('Connect Blink password reset API to send the link.'), findsNothing);
    expect(find.byType(TextFormField), findsOneWidget);
  });
}
