import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:supaquiz/features/auth/presentation/pages/auth_page.dart';

void main() {
  Future<void> pumpAuthPage(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AuthPage(),
      ),
    );
  }

  testWidgets('requires an email and password', (tester) async {
    await pumpAuthPage(tester);

    await tester.tap(find.text('Sign In').last);
    await tester.pump();

    expect(find.text('Please enter an email'), findsOneWidget);
    expect(find.text('Please enter a password'), findsOneWidget);
  });

  testWidgets('rejects an invalid email address', (tester) async {
    await pumpAuthPage(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'not-an-email');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.text('Sign In').last);
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsOneWidget);
  });
}
