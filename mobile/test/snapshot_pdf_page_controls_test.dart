import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/applications/application_pdf_viewer.dart';

void main() {
  testWidgets('PDF page controls move forward and disable at both ends', (
    tester,
  ) async {
    var page = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SnapshotPdfPageControls(
              currentPage: page,
              pageCount: 2,
              onPrevious: () => setState(() => page--),
              onNext: () => setState(() => page++),
            ),
          ),
        ),
      ),
    );

    expect(find.text('1 / 2'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.chevron_left),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.chevron_right),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    expect(find.text('1 / 2'), findsOneWidget);
  });
}
