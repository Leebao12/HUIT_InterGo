import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/applications/application_pdf_viewer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/snapshot_pdf');

  test(
    'PDF renderer maps open, render, and close channel operations',
    () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'openDocument' => {'documentId': 'pdf-1', 'pageCount': 2},
              'renderPage' => Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]),
              'closeDocument' => null,
              _ => throw MissingPluginException(call.method),
            };
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final renderer = SnapshotPdfRenderer(channel: channel);

      final document = await renderer.openDocument(
        Uint8List.fromList([0x25, 0x50, 0x44, 0x46]),
      );
      final pageBytes = await renderer.renderPage(
        documentId: document.documentId,
        pageIndex: 1,
        targetWidth: 1200,
      );
      await renderer.closeDocument(document.documentId);

      expect(document.pageCount, 2);
      expect(pageBytes, [0x89, 0x50, 0x4e, 0x47]);
      expect(calls.map((call) => call.method), [
        'openDocument',
        'renderPage',
        'closeDocument',
      ]);
      expect(calls[1].arguments, {
        'documentId': 'pdf-1',
        'pageIndex': 1,
        'targetWidth': 1200,
      });
    },
  );
}
