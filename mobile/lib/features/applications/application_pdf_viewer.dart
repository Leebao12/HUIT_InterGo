import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_providers.dart';
import 'application_providers.dart';

class PdfDocumentInfo {
  const PdfDocumentInfo({required this.documentId, required this.pageCount});

  final String documentId;
  final int pageCount;
}

class SnapshotPdfPageControls extends StatelessWidget {
  const SnapshotPdfPageControls({
    required this.currentPage,
    required this.pageCount,
    required this.onPrevious,
    required this.onNext,
    super.key,
  });

  final int currentPage;
  final int pageCount;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Trang trước',
        onPressed: currentPage == 0 ? null : onPrevious,
        icon: const Icon(Icons.chevron_left),
      ),
      Text('${currentPage + 1} / $pageCount'),
      IconButton(
        tooltip: 'Trang tiếp',
        onPressed: currentPage + 1 >= pageCount ? null : onNext,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class SnapshotPdfRenderer {
  const SnapshotPdfRenderer({
    this.channel = const MethodChannel('vn.interngo/snapshot_pdf'),
  });

  final MethodChannel channel;

  Future<PdfDocumentInfo> openDocument(Uint8List bytes) async {
    final result = await channel.invokeMapMethod<String, dynamic>(
      'openDocument',
      {'bytes': bytes},
    );
    final documentId = result?['documentId'] as String?;
    final pageCount = result?['pageCount'] as int?;
    if (documentId == null || pageCount == null || pageCount < 1) {
      throw const FormatException('PDF không có trang để hiển thị.');
    }
    return PdfDocumentInfo(documentId: documentId, pageCount: pageCount);
  }

  Future<Uint8List> renderPage({
    required String documentId,
    required int pageIndex,
    required int targetWidth,
  }) async {
    final bytes = await channel.invokeMethod<Uint8List>('renderPage', {
      'documentId': documentId,
      'pageIndex': pageIndex,
      'targetWidth': targetWidth,
    });
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Không thể dựng trang PDF.');
    }
    return bytes;
  }

  Future<void> closeDocument(String documentId) =>
      channel.invokeMethod<void>('closeDocument', {'documentId': documentId});
}

class ApplicationSnapshotPdfScreen extends ConsumerStatefulWidget {
  const ApplicationSnapshotPdfScreen({required this.fileId, super.key});

  final String fileId;

  @override
  ConsumerState<ApplicationSnapshotPdfScreen> createState() =>
      _ApplicationSnapshotPdfScreenState();
}

class _ApplicationSnapshotPdfScreenState
    extends ConsumerState<ApplicationSnapshotPdfScreen> {
  late Future<Uint8List> _pdfBytes;

  @override
  void initState() {
    super.initState();
    _pdfBytes = _loadPdf();
  }

  Future<Uint8List> _loadPdf() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref
        .read(applicationRepositoryProvider)
        .downloadSnapshotPdf(token: token, fileId: widget.fileId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tài liệu ứng tuyển')),
    body: FutureBuilder<Uint8List>(
      future: _pdfBytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const DetailPageSkeleton();
        }
        if (snapshot.hasError || snapshot.data == null) {
          final error = snapshot.error;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is ApiFailure
                      ? error.message
                      : 'Chưa tải được tài liệu PDF.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _pdfBytes = _loadPdf();
                  }),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          );
        }
        return SnapshotPdfViewer(pdfBytes: snapshot.data!);
      },
    ),
  );
}

class SnapshotPdfViewer extends StatefulWidget {
  const SnapshotPdfViewer({required this.pdfBytes, super.key});

  final Uint8List pdfBytes;

  @override
  State<SnapshotPdfViewer> createState() => _SnapshotPdfViewerState();
}

class _SnapshotPdfViewerState extends State<SnapshotPdfViewer> {
  static const SnapshotPdfRenderer _renderer = SnapshotPdfRenderer();

  final PageController _pageController = PageController();
  final Map<int, Future<Uint8List>> _renderedPages = {};
  String? _documentId;
  String? _error;
  int _pageCount = 0;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openDocument());
  }

  Future<void> _openDocument() async {
    try {
      final document = await _renderer.openDocument(widget.pdfBytes);
      if (!mounted) {
        unawaited(_closeDocument(document.documentId));
        return;
      }
      setState(() {
        _documentId = document.documentId;
        _pageCount = document.pageCount;
        _error = null;
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.message ?? 'Không đọc được tài liệu PDF.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on MissingPluginException {
      if (mounted) {
        setState(() => _error = 'Trình đọc PDF hiện chỉ có trên Android.');
      }
    }
  }

  Future<void> _closeDocument(String documentId) async {
    try {
      await _renderer.closeDocument(documentId);
    } on PlatformException {
      // The Android renderer may already be closing with the Activity.
    } on MissingPluginException {
      // This widget can be removed while the platform is shutting down.
    }
  }

  Future<Uint8List> _renderPage(int pageIndex, int width) {
    final existing = _renderedPages[pageIndex];
    if (existing != null) return existing;
    final documentId = _documentId;
    if (documentId == null) {
      return Future.error(StateError('PDF renderer is not ready.'));
    }
    final future = _renderer.renderPage(
      documentId: documentId,
      pageIndex: pageIndex,
      targetWidth: width,
    );
    _renderedPages[pageIndex] = future;
    return _renderedPages[pageIndex]!;
  }

  void _goToPage(int pageIndex) {
    if (pageIndex < 0 || pageIndex >= _pageCount) return;
    _pageController.animateToPage(
      pageIndex,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    final documentId = _documentId;
    if (documentId != null) unawaited(_closeDocument(documentId));
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(error, textAlign: TextAlign.center),
        ),
      );
    }
    if (_documentId == null) {
      return const DetailPageSkeleton();
    }
    final width =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(600, 2000)
            .toInt();
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _pageCount,
            onPageChanged: (page) {
              setState(() => _currentPage = page);
              _renderedPages.removeWhere(
                (index, _) => (index - page).abs() > 1,
              );
            },
            itemBuilder: (context, pageIndex) => FutureBuilder<Uint8List>(
              future: _renderPage(pageIndex, width),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const DetailPageSkeleton();
                }
                if (snapshot.hasError || snapshot.data == null) {
                  return const Center(
                    child: Text('Không thể hiển thị trang PDF.'),
                  );
                }
                return InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(
                    child: Image.memory(
                      snapshot.data!,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: SnapshotPdfPageControls(
            currentPage: _currentPage,
            pageCount: _pageCount,
            onPrevious: () => _goToPage(_currentPage - 1),
            onNext: () => _goToPage(_currentPage + 1),
          ),
        ),
      ],
    );
  }
}
