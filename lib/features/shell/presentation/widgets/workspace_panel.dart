import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/workspace/workspace.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../providers/panel_providers.dart';

/// Column 2: the active workspace's tools. Picking one opens it in column 3.
class WorkspacePanel extends ConsumerWidget {
  /// Current router location, used to highlight the open tool.
  final String location;

  const WorkspacePanel({super.key, required this.location});

  /// The most specific action whose route prefixes [location], so
  /// /financing/apply highlights "Apply Loan", not "Loan Book".
  static WorkspaceAction? _selected(Workspace ws, String location) {
    final path = Uri.parse(location).path;
    WorkspaceAction? best;
    for (final a in ws.actions) {
      final matches = path == a.route || path.startsWith('${a.route}/');
      if (matches && (best == null || a.route.length > best.route.length)) {
        best = a;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(workspaceProvider);
    final ws = state.current;
    final selected = _selected(ws, location);
    final fg = isDark ? AppColors.textOnDark : AppColors.textPrimary;
    final muted = isDark ? AppColors.textTertiary : AppColors.textSecondary;

    return Container(
      color: isDark ? AppColors.surfaceDark : AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(ws.icon, color: Colors.white, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ws.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h4.copyWith(color: fg),
                      ),
                      Text(
                        ws.tagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hide panel',
                  onPressed: () => ref.read(panelProvider.notifier).toggle(),
                  icon: Icon(Icons.chevron_left_rounded, color: muted),
                ),
              ],
            ),
          ),
          if (state.roles.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final role in state.roles)
                    ChoiceChip(
                      label: Text(role),
                      selected: role == state.active,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) =>
                          ref.read(workspaceProvider.notifier).switchTo(role),
                    ),
                ],
              ),
            ),
          Divider(
            height: 1,
            color: isDark ? AppColors.dividerDark : AppColors.divider,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              children: [
                for (final action in ws.actions)
                  _ActionTile(
                    action: action,
                    selected: identical(action, selected),
                    isDark: isDark,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final WorkspaceAction action;
  final bool selected;
  final bool isDark;

  const _ActionTile({
    required this.action,
    required this.selected,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    // Labels carry manual line breaks for the home grid; a list wants one line.
    final label = action.label.replaceAll('\n', ' ');
    final fg = selected
        ? (isDark ? Colors.white : AppColors.primaryDark)
        : (isDark ? AppColors.textOnDark : AppColors.textPrimary);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: () => context.go(action.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => context.go(action.route),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected
                  ? (isDark
                      ? AppColors.surfaceElevatedDark
                      : AppColors.primarySurface)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  action.icon,
                  size: 20,
                  color: selected
                      ? (isDark ? AppColors.primaryLight : AppColors.primary)
                      : (isDark
                          ? AppColors.textTertiary
                          : AppColors.textSecondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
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
