import 'package:hive_flutter/hive_flutter.dart';

/// Small per-device preferences (onboarding state, chosen role).
/// Every access is guarded so a storage failure never blocks the UI.
class AppPrefs {
  static const _boxName = 'app_prefs';

  static Future<Box> _box() => Hive.openBox(_boxName);

  static Future<bool> get onboardingDone async {
    try {
      return (await _box()).get('onboardingDone', defaultValue: false) as bool;
    } catch (_) {
      return false;
    }
  }

  static Future<String> get language async {
    try {
      return (await _box()).get('language', defaultValue: 'en') as String;
    } catch (_) {
      return 'en';
    }
  }

  static Future<void> setLanguage(String code) async {
    try {
      await (await _box()).put('language', code);
    } catch (_) {}
  }

  /// Whether this account has been seen to consent. Kept per account so the
  /// checklist works offline.
  static Future<bool> consentSeen(String uid) async {
    try {
      return (await _box()).get('consent_$uid', defaultValue: false) as bool;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setConsentSeen(String uid) async {
    try {
      await (await _box()).put('consent_$uid', true);
    } catch (_) {}
  }

  /// When this account opened its statement (newest last, at most 20).
  static Future<List<DateTime>> statementOpens(String uid) async {
    try {
      final raw = (await _box()).get('statementOpens_$uid');
      if (raw is! List) return const [];
      return raw.map((v) => DateTime.tryParse('$v')).whereType<DateTime>().toList();
    } catch (_) {
      return const [];
    }
  }

  /// Notes a visit to the statement. Visits within an hour count once.
  static Future<void> recordStatementOpen(String uid, {DateTime? now}) async {
    try {
      final at = now ?? DateTime.now();
      final opens = [...await statementOpens(uid)];
      if (opens.isNotEmpty && at.difference(opens.last).inMinutes.abs() < 60) return;
      opens.add(at);
      final keep = opens.length > 20 ? opens.sublist(opens.length - 20) : opens;
      await (await _box()).put('statementOpens_$uid', [for (final d in keep) d.toIso8601String()]);
    } catch (_) {}
  }

  /// Desktop three-column shell: width share of the middle column.
  static Future<double?> get panelRatio async {
    try {
      final v = (await _box()).get('panelRatio');
      return v is num ? v.toDouble() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setPanelRatio(double ratio) async {
    try {
      await (await _box()).put('panelRatio', ratio);
    } catch (_) {}
  }

  static Future<bool> get panelCollapsed async {
    try {
      return (await _box()).get('panelCollapsed', defaultValue: false) as bool;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setPanelCollapsed(bool collapsed) async {
    try {
      await (await _box()).put('panelCollapsed', collapsed);
    } catch (_) {}
  }

  static Future<String> get role async {
    try {
      return (await _box()).get('role', defaultValue: 'Farmer') as String;
    } catch (_) {
      return 'Farmer';
    }
  }

  /// All roles this person holds, e.g. a farmer who is also a buyer.
  static Future<List<String>> get roles async {
    try {
      final box = await _box();
      final stored = box.get('roles');
      if (stored is List && stored.isNotEmpty) return stored.cast<String>();
      return [box.get('role', defaultValue: 'Farmer') as String];
    } catch (_) {
      return ['Farmer'];
    }
  }

  /// Whose data this device currently holds, so it can be cleared when a
  /// different person signs in. Null when no one has signed in yet.
  static Future<String?> get dataOwnerUid async {
    try {
      return (await _box()).get('dataOwnerUid') as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setDataOwnerUid(String? uid) async {
    try {
      final box = await _box();
      if (uid == null) {
        await box.delete('dataOwnerUid');
      } else {
        await box.put('dataOwnerUid', uid);
      }
    } catch (_) {}
  }

  static Future<void> setRoles(List<String> roles) async {
    try {
      await (await _box()).put('roles', roles);
    } catch (_) {}
  }

  static Future<void> setRole(String role) async {
    try {
      await (await _box()).put('role', role);
    } catch (_) {}
  }

  /// Forgets the workspaces the last person used, so the next person on a
  /// shared phone starts as a farmer rather than inheriting them.
  static Future<void> resetRoles() async {
    try {
      final box = await _box();
      await box.put('roles', const ['Farmer']);
      await box.put('role', 'Farmer');
    } catch (_) {}
  }

  /// Someone who has an account has already been through the introduction, so
  /// after signing out they should land on the login screen, not the intro.
  static Future<void> markOnboardingSeen() async {
    try {
      await (await _box()).put('onboardingDone', true);
    } catch (_) {}
  }

  static Future<void> completeOnboarding(String role) async {
    try {
      final box = await _box();
      await box.put('onboardingDone', true);
      await box.put('role', role);
    } catch (_) {}
  }
}
