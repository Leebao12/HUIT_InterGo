import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/app/theme.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';
import 'package:interngo_mobile/features/company/company_providers.dart';
import 'package:interngo_mobile/features/company/company_repository.dart';
import 'package:interngo_mobile/features/company/company_screens.dart';

const _industryLabel = 'Công nghệ thông tin và chuyển đổi số';
const _companyName = 'AcceptanceLab20261010';

void main() {
  const layouts = [
    (width: 390.0, height: 844.0, textScale: 1.0),
    (width: 360.0, height: 800.0, textScale: 1.0),
    (width: 360.0, height: 800.0, textScale: 1.3),
    (width: 390.0, height: 844.0, textScale: 2.0),
    (width: 360.0, height: 800.0, textScale: 2.0),
  ];
  for (final layout in layouts) {
    testWidgets(
      'Company industry dropdown fits ${layout.width}x${layout.height} at ${layout.textScale}x text',
      (tester) async {
        tester.view.physicalSize = Size(layout.width, layout.height);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_companyScreen(textScale: layout.textScale));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final layoutException = tester.takeException();
        expect(layoutException, isNull, reason: 'The field must not overflow.');

        final companyDropdownFinder = find.byType(
          DropdownButtonFormField<String>,
        );
        expect(companyDropdownFinder, findsOneWidget);
        final companyNameFinder = find.descendant(
          of: companyDropdownFinder,
          matching: find.text(_companyName),
        );
        final companyName = tester.renderObject<RenderParagraph>(
          companyNameFinder,
        );
        expect(companyName.didExceedMaxLines, isFalse);
        final companyFieldRect = tester.getRect(
          find
              .ancestor(
                of: companyNameFinder,
                matching: find.byType(InputDecorator),
              )
              .first,
        );
        final companyNameRect = tester.getRect(companyNameFinder);
        expect(
          tester
              .getRect(find.text('Công ty đang quản lý'))
              .overlaps(companyNameRect),
          isFalse,
        );
        final companyArrowRect = tester.getRect(
          find.descendant(
            of: companyDropdownFinder,
            matching: find.byIcon(Icons.arrow_drop_down),
          ),
        );
        expect(companyFieldRect.contains(companyNameRect.topLeft), isTrue);
        expect(companyFieldRect.contains(companyNameRect.bottomRight), isTrue);
        expect(companyFieldRect.contains(companyArrowRect.topLeft), isTrue);
        expect(companyFieldRect.contains(companyArrowRect.bottomRight), isTrue);

        final dropdownFinder = find.byType(DropdownButtonFormField<String?>);
        expect(dropdownFinder, findsOneWidget);
        expect(find.text('Lĩnh vực'), findsOneWidget);
        expect(find.text('Chọn lĩnh vực'), findsOneWidget);

        final placeholderFinder = find.text('Chọn lĩnh vực');
        final placeholder = tester.renderObject<RenderParagraph>(
          placeholderFinder,
        );
        expect(
          placeholder.didExceedMaxLines,
          isFalse,
          reason: 'The placeholder must remain fully readable.',
        );
        if (layout.textScale == 2) {
          expect(
            placeholder.size.height,
            greaterThan(48),
            reason: 'Large text should wrap instead of being ellipsized.',
          );
        }

        final decorationFinder = find
            .ancestor(
              of: placeholderFinder,
              matching: find.byType(InputDecorator),
            )
            .first;
        final fieldRect = tester.getRect(decorationFinder);
        final placeholderRect = tester.getRect(placeholderFinder);
        expect(fieldRect.contains(placeholderRect.topLeft), isTrue);
        expect(fieldRect.contains(placeholderRect.bottomRight), isTrue);
        final arrowFinder = find.descendant(
          of: dropdownFinder,
          matching: find.byIcon(Icons.arrow_drop_down),
        );
        final arrowRect = tester.getRect(arrowFinder);
        expect(fieldRect.contains(arrowRect.topLeft), isTrue);
        expect(fieldRect.contains(arrowRect.bottomRight), isTrue);

        final labelRect = tester.getRect(find.text('Lĩnh vực'));
        expect(
          labelRect.overlaps(placeholderRect),
          isFalse,
          reason: 'The floating label must not overlap the dropdown value.',
        );
        await tester.tap(arrowFinder);
        await tester.pumpAndSettle();
        expect(find.text(_industryLabel), findsOneWidget);
        await tester.tap(find.text(_industryLabel));
        await tester.pumpAndSettle();
        final selectedFinder = find.text(_industryLabel);
        expect(selectedFinder, findsOneWidget);
        expect(
          tester
              .renderObject<RenderParagraph>(selectedFinder)
              .didExceedMaxLines,
          isFalse,
        );
        expect(
          find.descendant(
            of: dropdownFinder,
            matching: find.byIcon(Icons.arrow_drop_down),
          ),
          findsOneWidget,
        );
        final selectedRect = tester.getRect(selectedFinder);
        final selectedFieldRect = tester.getRect(
          find
              .ancestor(
                of: selectedFinder,
                matching: find.byType(InputDecorator),
              )
              .first,
        );
        expect(selectedFieldRect.contains(selectedRect.topLeft), isTrue);
        expect(selectedFieldRect.contains(selectedRect.bottomRight), isTrue);
        expect(
          tester.getRect(find.text('Lĩnh vực')).overlaps(selectedRect),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Widget _companyScreen({required double textScale}) {
  return ProviderScope(
    overrides: [
      firebaseUserProvider.overrideWithValue(
        AsyncData<firebase.User?>(_FakeFirebaseUser()),
      ),
      companyRepositoryProvider.overrideWithValue(_FakeCompanyRepository()),
    ],
    child: MaterialApp(
      theme: InternGoTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const CompanyManagementScreen(),
    ),
  );
}

class _FakeFirebaseUser extends Fake implements firebase.User {
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'test-token';
}

class _FakeCompanyRepository extends Fake implements CompanyRepository {
  @override
  Future<List<Map<String, dynamic>>> mine({required String token}) async {
    return [
      {
        'id': 'company-1',
        'name': _companyName,
        'industry': null,
        'description': 'Doanh nghiệp công nghệ phục vụ sinh viên.',
        'address': 'Ho Chi Minh City',
        'contactEmail': 'recruiter@example.test',
        'phone': '0900000000',
        'website': null,
        'taxCode': null,
      },
      {'id': 'company-2', 'name': 'NovaTech Solutions'},
    ];
  }

  @override
  Future<Map<String, dynamic>> catalogs({required String token}) async {
    return {
      'industries': [
        {'key': 'TECH', 'label': _industryLabel},
      ],
    };
  }
}
