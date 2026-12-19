import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/company/company_screens.dart';

void main() {
  testWidgets(
    'Company image controls report current assets and upload choice',
    (tester) async {
      String? selectedPurpose;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CompanyImageControls(
              hasLogo: false,
              hasCover: true,
              enabled: true,
              onUpload: (purpose) => selectedPurpose = purpose,
            ),
          ),
        ),
      );

      expect(find.text('Chưa có logo'), findsOneWidget);
      expect(find.text('Đã có ảnh bìa'), findsOneWidget);
      await tester.tap(find.text('Tải logo'));
      expect(selectedPurpose, 'COMPANY_LOGO');
      await tester.tap(find.text('Thay ảnh bìa'));
      expect(selectedPurpose, 'COMPANY_COVER');
    },
  );

  testWidgets('Company image controls disable both uploads while busy', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CompanyImageControls(
            hasLogo: false,
            hasCover: false,
            enabled: true,
            uploadingPurpose: 'COMPANY_COVER',
            onUpload: _ignoreUpload,
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Tải logo'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Đang tải ảnh bìa…'),
          )
          .onPressed,
      isNull,
    );
  });
}

void _ignoreUpload(String _) {}
