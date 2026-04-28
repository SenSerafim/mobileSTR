import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:str_mobile/core/theme/app_theme.dart';

void main() {
  testWidgets('Theme builds without exceptions', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const Scaffold(body: Text('smoke')),
        ),
      ),
    );
    expect(find.text('smoke'), findsOneWidget);
  });
}
