import 'package:flutter/material.dart';

import '../core/app_colors.dart';

/// Merender gambar laporan secara aman untuk URL jaringan maupun asset lokal.
class ReportImage extends StatelessWidget {
  final String source;
  final BoxFit fit;
  final double? width;
  final Widget Function()? fallbackBuilder;

  const ReportImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.width,
    this.fallbackBuilder,
  });

  static bool isNetworkUrl(String path) {
    final trimmed = path.trim();
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final fallback = fallbackBuilder?.call() ??
        const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.teal600,
            size: 32,
          ),
        );

    final normalized = source.trim();
    if (normalized.isEmpty) return fallback;

    if (isNetworkUrl(normalized)) {
      return Image.network(
        normalized,
        fit: fit,
        width: width,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.teal600,
            ),
          );
        },
      );
    }

    return Image.asset(
      normalized,
      fit: fit,
      width: width,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
