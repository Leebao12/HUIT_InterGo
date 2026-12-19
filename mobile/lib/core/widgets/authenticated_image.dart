import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_providers.dart';

/// Displays an image fetched from `GET /v1/files/:fileId` with a Bearer token,
/// falling back to [fallbackBuilder] when unavailable or loading.
class AuthenticatedImage extends ConsumerStatefulWidget {
  const AuthenticatedImage({
    required this.fileId,
    required this.fallbackBuilder,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.allowPublicFallback = false,
    super.key,
  });

  final String? fileId;
  final WidgetBuilder fallbackBuilder;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final bool allowPublicFallback;

  @override
  ConsumerState<AuthenticatedImage> createState() => _AuthenticatedImageState();
}

class _AuthenticatedImageState extends ConsumerState<AuthenticatedImage> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fileId != widget.fileId) {
      _load();
    }
  }

  void _load() {
    final fileId = widget.fileId;
    if (fileId == null || fileId.isEmpty) {
      _bytesFuture = null;
      return;
    }
    _bytesFuture = _fetchBytes(fileId);
  }

  Future<Uint8List?> _fetchBytes(String fileId) async {
    try {
      final token = await ref.read(firebaseIdTokenProvider.future);
      final api = ref.read(apiClientProvider);
      if (token != null && token.isNotEmpty) {
        return await api.getBytes('v1/files/$fileId', idToken: token);
      }
      if (widget.allowPublicFallback) {
        return await api.getBytes('v1/public/files/$fileId', idToken: null);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final future = _bytesFuture;
    if (future == null) {
      return widget.fallbackBuilder(context);
    }
    return FutureBuilder<Uint8List?>(
      future: future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return widget.fallbackBuilder(context);
        }
        Widget image = Image.memory(
          bytes,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, _, _) => widget.fallbackBuilder(context),
        );
        if (widget.borderRadius != null) {
          image = ClipRRect(borderRadius: widget.borderRadius!, child: image);
        }
        return image;
      },
    );
  }
}
