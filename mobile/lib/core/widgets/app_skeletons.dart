import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// GPU-friendly shimmer effect that automatically adapts to Light & Dark theme
/// and respects platform reduced-motion preferences.
class AppShimmer extends StatefulWidget {
  const AppShimmer({required this.child, super.key});

  final Widget child;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final colors = context.appColors;

    if (disableAnimations) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = (_controller.value * 2.4) - 1.2;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide, -0.2),
              end: Alignment(1.0 + slide, 0.2),
              colors: [
                colors.shimmerBase,
                colors.shimmerHighlight,
                colors.shimmerBase,
              ],
              stops: const [0.1, 0.5, 0.9],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    this.width,
    this.height = 14,
    this.borderRadius = 10,
    super.key,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.shimmerBase,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Sleek animated shimmer bar for background refresh / pagination states.
class AppRefreshBar extends StatefulWidget {
  const AppRefreshBar({this.height = 3, super.key});

  final double height;

  @override
  State<AppRefreshBar> createState() => _AppRefreshBarState();
}

class _AppRefreshBarState extends State<AppRefreshBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.height),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: disableAnimations
            ? ColoredBox(color: colors.primary)
            : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = _controller.value;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1.5 + t * 3, 0),
                        end: Alignment(-0.5 + t * 3, 0),
                        colors: [
                          colors.primarySurface,
                          colors.primary,
                          colors.teal,
                          colors.primarySurface,
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Smooth 3-dot animated loader for action buttons (replaces raw spinners).
class ButtonLoadingDots extends StatefulWidget {
  const ButtonLoadingDots({this.color, this.size = 6, super.key});

  final Color? color;
  final double size;

  @override
  State<ButtonLoadingDots> createState() => _ButtonLoadingDotsState();
}

class _ButtonLoadingDotsState extends State<ButtonLoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dotColor = widget.color ?? Theme.of(context).colorScheme.onPrimary;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          3,
          (_) => Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.size * 0.3),
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_controller.value - index * 0.2) % 1.0;
            final scale =
                0.65 + 0.45 * (1 - (phase - 0.5).abs() * 2).clamp(0.0, 1.0);
            final alpha = (0.45 + 0.55 * scale).clamp(0.0, 1.0);
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.size * 0.3),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: dotColor.withValues(alpha: alpha),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Modern skeleton for Job / Card lists.
class JobListSkeleton extends StatelessWidget {
  const JobListSkeleton({this.itemCount = 4, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, _) => const _JobCardSkeleton(),
      ),
    );
  }
}

class _JobCardSkeleton extends StatelessWidget {
  const _JobCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SkeletonBox(width: 48, height: 48, borderRadius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SkeletonBox(width: 190, height: 16),
                      SizedBox(height: 8),
                      SkeletonBox(width: 120, height: 12),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const SkeletonBox(width: 32, height: 32, borderRadius: 10),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: const [
                SkeletonBox(width: 82, height: 26, borderRadius: 20),
                SizedBox(width: 8),
                SkeletonBox(width: 96, height: 26, borderRadius: 20),
                SizedBox(width: 8),
                SkeletonBox(width: 72, height: 26, borderRadius: 20),
              ],
            ),
            const SizedBox(height: 14),
            const SkeletonBox(width: double.infinity, height: 12),
          ],
        ),
      ),
    );
  }
}

/// Modern skeleton for detail screens (Job Detail, Application Detail, Interview Detail, Report Detail).
class DetailPageSkeleton extends StatelessWidget {
  const DetailPageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      SkeletonBox(width: 56, height: 56, borderRadius: 16),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 200, height: 18),
                            SizedBox(height: 8),
                            SkeletonBox(width: 130, height: 13),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: const [
                      SkeletonBox(width: 90, height: 28, borderRadius: 20),
                      SizedBox(width: 8),
                      SkeletonBox(width: 110, height: 28, borderRadius: 20),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SkeletonBox(width: 140, height: 16),
                  SizedBox(height: 14),
                  SkeletonBox(width: double.infinity, height: 12),
                  SizedBox(height: 8),
                  SkeletonBox(width: double.infinity, height: 12),
                  SizedBox(height: 8),
                  SkeletonBox(width: 240, height: 12),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonBox(width: double.infinity, height: 52, borderRadius: 14),
        ],
      ),
    );
  }
}

/// Modern skeleton for conversation & notification lists.
class ConversationListSkeleton extends StatelessWidget {
  const ConversationListSkeleton({this.itemCount = 6, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, _) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: const [
                SkeletonBox(width: 48, height: 48, borderRadius: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 160, height: 15),
                      SizedBox(height: 8),
                      SkeletonBox(width: double.infinity, height: 12),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                SkeletonBox(width: 42, height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modern skeleton for chat message threads.
class ChatThreadSkeleton extends StatelessWidget {
  const ChatThreadSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const [
          Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 220, height: 48, borderRadius: 18),
          ),
          SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: SkeletonBox(width: 190, height: 44, borderRadius: 18),
          ),
          SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 250, height: 64, borderRadius: 18),
          ),
          SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: SkeletonBox(width: 160, height: 40, borderRadius: 18),
          ),
        ],
      ),
    );
  }
}

/// Modern skeleton for dashboard / profile / form screens.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const SkeletonBox(width: double.infinity, height: 140, borderRadius: 24),
          const SizedBox(height: 16),
          Row(
            children: const [
              Expanded(child: SkeletonBox(height: 88, borderRadius: 18)),
              SizedBox(width: 12),
              Expanded(child: SkeletonBox(height: 88, borderRadius: 18)),
            ],
          ),
          const SizedBox(height: 16),
          const _JobCardSkeleton(),
          const SizedBox(height: 12),
          const _JobCardSkeleton(),
        ],
      ),
    );
  }
}
