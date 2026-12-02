import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../theme/app_colors.dart';
import '../providers/panel_providers.dart';

/// Desktop body: a resizable, collapsible [middle] column beside the [detail]
/// column, inside one rounded surface. The sidebar (column 1) lives outside.
///
/// ```
/// ┌─────────┬──────────┬───────────────────────┐
/// │ Sidebar │  middle  ┆       detail          │
/// │ (col 1) │ (col 2)  ┆       (col 3)         │
/// └─────────┴──────────┴───────────────────────┘
/// ```
class ThreeColumnLayout extends ConsumerStatefulWidget {
  final Widget middle;
  final Widget detail;

  const ThreeColumnLayout({super.key, required this.middle, required this.detail});

  static const double minMiddleWidth = 240;
  static const double maxMiddleWidth = 420;

  @override
  ConsumerState<ThreeColumnLayout> createState() => _ThreeColumnLayoutState();
}

class _ThreeColumnLayoutState extends ConsumerState<ThreeColumnLayout> {
  bool _resizing = false;

  double _middleWidth(double total, PanelState panel) => panel.collapsed
      ? 0
      : (total * panel.ratio).clamp(
          ThreeColumnLayout.minMiddleWidth,
          ThreeColumnLayout.maxMiddleWidth,
        );

  @override
  Widget build(BuildContext context) {
    final panel = ref.watch(panelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.dividerDark : AppColors.border;

    return Container(
      margin: const EdgeInsets.fromLTRB(0, 0, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final total = constraints.maxWidth;
          final width = _middleWidth(total, panel);
          // OverflowBox keeps the content laid out at a fixed width while the
          // column animates open, so list tiles never see a 14px constraint.
          final contentWidth = width.clamp(
            ThreeColumnLayout.minMiddleWidth,
            ThreeColumnLayout.maxMiddleWidth,
          );

          return Row(
            children: [
              ClipRect(
                child: AnimatedContainer(
                  // No easing while dragging, or the column trails the cursor.
                  duration: _resizing
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  curve: Curves.easeInOutCubic,
                  width: width,
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: contentWidth,
                    maxWidth: contentWidth,
                    child: panel.collapsed ? const SizedBox.shrink() : widget.middle,
                  ),
                ),
              ),
              panel.collapsed
                  ? _CollapsedHandle(
                      onTap: () => ref.read(panelProvider.notifier).toggle(),
                    )
                  : _ResizeHandle(
                      resizing: _resizing,
                      onStart: () => setState(() => _resizing = true),
                      onDrag: (dx) {
                        final next = (width + dx) / total;
                        ref.read(panelProvider.notifier).setRatio(next);
                      },
                      onEnd: () {
                        setState(() => _resizing = false);
                        ref.read(panelProvider.notifier).commitRatio();
                      },
                      onDoubleTap: () => ref.read(panelProvider.notifier).toggle(),
                    ),
              Expanded(child: widget.detail),
            ],
          );
        },
      ),
    );
  }
}

class _ResizeHandle extends StatelessWidget {
  final bool resizing;
  final VoidCallback onStart;
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;
  final VoidCallback onDoubleTap;

  const _ResizeHandle({
    required this.resizing,
    required this.onStart,
    required this.onDrag,
    required this.onEnd,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => onStart(),
      onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
      onHorizontalDragEnd: (_) => onEnd(),
      onHorizontalDragCancel: onEnd,
      onDoubleTap: onDoubleTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: Container(
          width: 8,
          color: resizing
              ? AppColors.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: resizing ? 4 : 2,
              height: 34,
              decoration: BoxDecoration(
                color: resizing
                    ? AppColors.primary
                    : (isDark ? AppColors.dividerDark : AppColors.borderStrong),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapsedHandle extends StatelessWidget {
  final VoidCallback onTap;

  const _CollapsedHandle({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Tooltip(
      message: 'Show panel',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: SizedBox(
            width: 24,
            child: Center(
              child: Container(
                width: 22,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.surfaceElevatedDark
                      : AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: isDark ? AppColors.textOnDark : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
