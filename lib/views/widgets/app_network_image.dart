import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Shared cached network image widget with memory decode resizing and
/// smooth fade-in to avoid jank and redundant image downloads across pages.
class AppNetworkImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final Widget? placeholder;
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.memCacheWidth,
    this.memCacheHeight,
    this.placeholder,
    this.errorWidget,
  });

  int? _resolveCacheDim(int? explicit, double? size) {
    if (explicit != null && explicit > 0) return explicit;
    if (size != null && size.isFinite && size > 0) {
      return (size * 2).round();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) {
      return errorWidget ?? const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultPlaceholder = Container(
      width: width,
      height: height,
      color: isDark ? const Color(0xFF0E172B) : const Color(0xFFF1F5FD),
    );

    return CachedNetworkImage(
      imageUrl: trimmed,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      memCacheWidth: _resolveCacheDim(memCacheWidth, width),
      memCacheHeight: _resolveCacheDim(memCacheHeight, height),
      fadeInDuration: const Duration(milliseconds: 160),
      fadeOutDuration: const Duration(milliseconds: 100),
      placeholder: (_, _) => placeholder ?? defaultPlaceholder,
      errorWidget: (_, _, _) =>
          errorWidget ??
          Container(
            width: width,
            height: height,
            color: isDark ? const Color(0xFF152038) : Colors.grey.shade200,
            child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
          ),
    );
  }
}
