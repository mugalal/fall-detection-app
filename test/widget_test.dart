import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_walking_aid/main.dart';

void main() {
  testWidgets('App loads correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const SmartWalkingAidApp(
        home: Scaffold(body: Center(child: Text('Smart Walking Aid'))),
      ),
    );

    expect(find.text('Smart Walking Aid'), findsOneWidget);
  });
}
