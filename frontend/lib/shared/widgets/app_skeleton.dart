import 'package:flutter/material.dart';
import 'package:frontend/core/constants/app_colors.dart';

/// Smooth shimmer skeleton box matching ScanX card & list surfaces.
class AppSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const AppSkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.borderRadius = 8,
  });

  @override
  State<AppSkeletonBox> createState() => _AppSkeletonBoxState();
}

class _AppSkeletonBoxState extends State<AppSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(-1.5 + 3.0 * t, 0),
              end: Alignment(-0.5 + 3.0 * t, 0),
              colors: const [
                Color(0xFFEEF2F7),
                Color(0xFFE2E8F0),
                Color(0xFFEEF2F7),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton list for Contacts Directory loading state.
class AppContactListSkeleton extends StatelessWidget {
  final int count;
  const AppContactListSkeleton({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      itemBuilder: (_, _) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            const AppSkeletonBox(width: 44, height: 44, borderRadius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  AppSkeletonBox(width: 140, height: 14),
                  SizedBox(height: 7),
                  AppSkeletonBox(width: 185, height: 11),
                  SizedBox(height: 6),
                  AppSkeletonBox(width: 110, height: 10),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const AppSkeletonBox(width: 34, height: 34, borderRadius: 999),
            const SizedBox(width: 6),
            const AppSkeletonBox(width: 34, height: 34, borderRadius: 999),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cards for India Business Expos loading state.
class AppExpoListSkeleton extends StatelessWidget {
  final int count;
  const AppExpoListSkeleton({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: List.generate(
          count,
          (_) => Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppSkeletonBox(
                  width: double.infinity,
                  height: 132,
                  borderRadius: 0,
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      AppSkeletonBox(width: 90, height: 18, borderRadius: 999),
                      SizedBox(height: 10),
                      AppSkeletonBox(width: 220, height: 16),
                      SizedBox(height: 8),
                      AppSkeletonBox(width: 170, height: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Skeleton cards for Subscription Plans loading state.
class AppPlansSkeleton extends StatelessWidget {
  final int count;
  const AppPlansSkeleton({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (_) => Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSkeletonBox(width: 120, height: 20),
              SizedBox(height: 8),
              AppSkeletonBox(width: 230, height: 12),
              SizedBox(height: 14),
              AppSkeletonBox(width: 90, height: 28),
              SizedBox(height: 14),
              AppSkeletonBox(width: 190, height: 12),
              SizedBox(height: 8),
              AppSkeletonBox(width: 165, height: 12),
              SizedBox(height: 16),
              AppSkeletonBox(width: double.infinity, height: 42, borderRadius: 12),
            ],
          ),
        ),
      ),
    );
  }
}
