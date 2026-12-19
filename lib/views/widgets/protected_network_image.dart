import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/constants/api_constants.dart';
import '../../services/api/upload_api_service.dart';
import 'app_network_image.dart';

/// Displays either an authenticated/encrypted KYC document (`/uploads/kyc/...`)
/// or a standard network image (resolving relative `/uploads/...` paths).
class ProtectedNetworkImage extends StatefulWidget {
  final String url;
  final double? height;
  final double? width;
  final BoxFit fit;
  final Widget Function(BuildContext)? errorBuilder;

  const ProtectedNetworkImage({
    super.key,
    required this.url,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.errorBuilder,
  });

  @override
  State<ProtectedNetworkImage> createState() => _ProtectedNetworkImageState();
}

class _ProtectedNetworkImageState extends State<ProtectedNetworkImage> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    _initFetch();
  }

  @override
  void didUpdateWidget(covariant ProtectedNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _initFetch();
    }
  }

  void _initFetch() {
    if (ApiConstants.isProtectedKycUrl(widget.url)) {
      _bytesFuture = UploadApiService().fetchProtectedBytes(widget.url);
    } else {
      _bytesFuture = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_bytesFuture != null) {
      return FutureBuilder<Uint8List?>(
        future: _bytesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return SizedBox(
              height: widget.height ?? 160,
              width: widget.width,
              child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final bytes = snapshot.data;
          if (bytes == null || bytes.isEmpty) {
            return widget.errorBuilder?.call(context) ??
                const Center(child: Text("Failed to load protected document"));
          }
          return Image.memory(
            bytes,
            height: widget.height,
            width: widget.width,
            fit: widget.fit,
            errorBuilder: (ctx, error, stackTrace) =>
                widget.errorBuilder?.call(ctx) ??
                const Center(child: Text("Failed to decode image")),
          );
        },
      );
    }

    final resolved = ApiConstants.resolveMediaUrl(widget.url);
    return AppNetworkImage(
      imageUrl: resolved,
      height: widget.height,
      width: widget.width,
      fit: widget.fit,
      errorWidget: widget.errorBuilder?.call(context) ??
          const Center(child: Text("Failed to load image")),
    );
  }
}
