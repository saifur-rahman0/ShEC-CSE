import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:ShEC_CSE/core/services/theme_service.dart';

class SkeletonWidget extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxShape shape;

  const SkeletonWidget({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.shape = BoxShape.rectangle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isNight = ThemeService.instance.themeMode == AppThemeMode.night;
    final isDark = isNight || ThemeService.instance.themeMode == AppThemeMode.dark;

    final baseColor = isDark ? colors.onSurface.withOpacity(0.1) : colors.onSurface.withOpacity(0.05);
    final highlightColor = isDark ? colors.onSurface.withOpacity(0.2) : colors.onSurface.withOpacity(0.15);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: baseColor,
          shape: shape,
          borderRadius: shape == BoxShape.rectangle ? BorderRadius.circular(borderRadius) : null,
        ),
      ),
    );
  }
}

class ListSkeletonWidget extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const ListSkeletonWidget({super.key, this.itemCount = 5, this.itemHeight = 100});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonWidget(width: 80, height: 80, borderRadius: 12),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    SkeletonWidget(width: double.infinity, height: 16),
                    SizedBox(height: 8),
                    SkeletonWidget(width: 150, height: 14),
                    SizedBox(height: 8),
                    SkeletonWidget(width: 100, height: 14),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class GridSkeletonWidget extends StatelessWidget {
  final int itemCount;

  const GridSkeletonWidget({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 0.85,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        return const SkeletonWidget(
          width: double.infinity,
          height: double.infinity,
          borderRadius: 16,
        );
      },
    );
  }
}
