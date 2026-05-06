import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bottle_detection_app/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const BottleDetectionApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
