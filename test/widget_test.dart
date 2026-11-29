// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'package:dumurpur_darbar_flutter/main.dart';

void main() {
  testWidgets('renders the Dumurpur dashboard shell', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Dashboard(language: Language.bengali, onLanguageChanged: _ignoreLanguage),
    ));

    expect(find.byType(Dashboard), findsOneWidget);
  });
}

void _ignoreLanguage(Language _) {}
