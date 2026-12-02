import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/app_prefs.dart';

/// Size and visibility of the middle column in the desktop three-column shell.
class PanelState {
  /// Share of the width right of the sidebar that the middle column takes.
  final double ratio;
  final bool collapsed;

  const PanelState({this.ratio = defaultRatio, this.collapsed = false});

  static const defaultRatio = 0.26;
  static const minRatio = 0.15;
  static const maxRatio = 0.5;

  PanelState copyWith({double? ratio, bool? collapsed}) =>
      PanelState(ratio: ratio ?? this.ratio, collapsed: collapsed ?? this.collapsed);
}

/// Remembers how the person arranged the columns, per device.
class PanelNotifier extends Notifier<PanelState> {
  @override
  PanelState build() {
    _load();
    return const PanelState();
  }

  Future<void> _load() async {
    final ratio = await AppPrefs.panelRatio;
    final collapsed = await AppPrefs.panelCollapsed;
    // Providers are rebuilt on sign-out; do not write into a disposed notifier.
    if (!ref.mounted) return;
    state = PanelState(
      ratio: (ratio ?? PanelState.defaultRatio)
          .clamp(PanelState.minRatio, PanelState.maxRatio),
      collapsed: collapsed,
    );
  }

  /// Called continuously while dragging; not persisted until [commitRatio].
  void setRatio(double ratio) {
    state = state.copyWith(
      ratio: ratio.clamp(PanelState.minRatio, PanelState.maxRatio),
    );
  }

  Future<void> commitRatio() => AppPrefs.setPanelRatio(state.ratio);

  Future<void> toggle() async {
    state = state.copyWith(collapsed: !state.collapsed);
    await AppPrefs.setPanelCollapsed(state.collapsed);
  }
}

final panelProvider =
    NotifierProvider<PanelNotifier, PanelState>(PanelNotifier.new);
