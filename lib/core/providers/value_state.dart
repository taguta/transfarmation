import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A single piece of UI state (a selected tab, a filter, a busy flag).
///
/// Replaces Riverpod 2's `StateProvider`, which Riverpod 3 moved to a legacy
/// import. Declare one with [valueStateProvider] and change it with
/// [ValueState.set] or [ValueState.modify]:
///
/// ```dart
/// final filterProvider = valueStateProvider<String>('all');
/// ref.read(filterProvider.notifier).set('open');
/// ```
class ValueState<T> extends Notifier<T> {
  ValueState(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  void set(T value) => state = value;

  void modify(T Function(T current) change) => state = change(state);
}

/// Creates a provider holding one value, starting at [initial].
NotifierProvider<ValueState<T>, T> valueStateProvider<T>(T initial) =>
    NotifierProvider<ValueState<T>, T>(() => ValueState<T>(initial));
