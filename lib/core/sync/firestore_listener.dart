import '../../features/farm_records/domain/field_boundary.dart';
import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqflite/sqflite.dart';
import '../../features/financing/infrastructure/datasource/local/loan_sqlite.dart';
import '../../features/home/domain/home_model.dart';
import '../../features/home/infrastructure/home_model_store.dart';
import 'command_outcomes.dart';
import 'command_types.dart';
import '../data/sync_outbox.dart';

/// Keeps the local database in step with the cloud for the signed-in user.
///
/// * The user's own records are watched with real-time listeners on small,
///   per-user queries. A listener costs reads only when a document changes,
///   so nothing is billed while data stands still, and a lender's decision or
///   an agronomist's reply arrives within seconds.
/// * Shared reference data (offers, prices, inputs, alerts, posts, products)
///   is read on sign-in and then every [referenceInterval].
class FirestoreListener {
  final FirebaseFirestore firestore;
  final Database db;

  StreamSubscription<User?>? _authSub;
  final List<StreamSubscription<dynamic>> _subs = [];
  final Set<String> _rebuildRequested = {};
  Timer? _referenceTimer;

  /// Called after cloud data has been written locally so screens can reload.
  final void Function()? onPulled;

  static const referenceInterval = Duration(minutes: 30);

  FirestoreListener(this.firestore, this.db, {this.onPulled}) : _outcomes = CommandOutcomes(db);

  final CommandOutcomes _outcomes;

  /// Starts watching Firebase Auth state. Listeners are attached when a user
  /// signs in and cancelled when they sign out.
  void start() {
    _authSub?.cancel();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      _stopAll();
      if (user != null) {
        _listenToUser(user.uid);
        refreshReference();
        _referenceTimer = Timer.periodic(referenceInterval, (_) => refreshReference());
      }
    });
  }

  // ── Per-user listeners ────────────────────────────────────────────

  void _listenToUser(String uid) {
    Query<Map<String, dynamic>> mine(String collection, [String field = 'farmerId']) =>
        firestore.collection(collection).where(field, isEqualTo: uid);

    // The server's verdict on each command this phone sent (money records are
    // written by a Cloud Function, not by the phone). The newest 100 cover
    // anything still waiting; finished commands are removed after 30 days.
    _watch(
      'commands',
      firestore
          .collection('users')
          .doc(uid)
          .collection('commands')
          .where('status', whereIn: ['applied', 'rejected'])
          .orderBy('createdAt', descending: true)
          .limit(100),
      (id, d) => _outcomes.apply(id, d),
    );

    _watchHome(uid);

    // The ledger is written by the server, so a new phone (or a reinstall)
    // gets the farmer's lines back from here.
    _watch('ledger_entries', mine('ledger_entries'), (id, d) async {
      final type = d['type'];
      final date = _time(d['date']);
      if ((type != 'income' && type != 'expense') || date == null) return;
      await _upsertIfNotPending('ledger_entries', id, {
        'id': id,
        'farmerId': uid,
        'type': type,
        'category': d['category'] as String? ?? '',
        'amount': _num(d['amount']),
        'note': d['note'] as String? ?? '',
        'date': date,
        'groupId': d['groupId'] as String?,
        'voidedAt': _time(d['voidedAt']),
      });
    });

    _watch('loans', mine('loans'), (id, d) => _upsertIfNotPending('loans', id, {
      'id': id,
      'farmerId': d['farmerId'] as String? ?? '',
      'amount': _num(d['amount']),
      'status': d['status'] as String? ?? 'pending',
      'createdAt': d['createdAt'] as String? ?? '',
      'lenderName': d['lenderName'] as String?,
      'decisionNote': d['decisionNote'] as String?,
    }));

    // Offers I made, and offers on my listings.
    for (final side in ['buyerId', 'sellerId']) {
      _watch('marketplace_offers_$side', mine('marketplace_offers', side), (id, d) => _upsertIfNotPending('marketplace_offers', id, {
        'id': id,
        'productId': d['productId'] as String? ?? '',
        'productTitle': d['productTitle'] as String?,
        'sellerId': d['sellerId'] as String? ?? '',
        'buyerId': d['buyerId'] as String? ?? '',
        'buyerName': d['buyerName'] as String?,
        'listedPrice': _num(d['listedPrice']),
        'offeredPrice': _num(d['offeredPrice']),
        'message': d['message'] as String? ?? '',
        'status': d['status'] as String? ?? 'pending',
        'createdAt': d['createdAt'] as String? ?? DateTime.now().toUtc().toIso8601String(),
        'respondedAt': d['respondedAt'] as String?,
      }));
    }

    _watch('loan_payments', mine('loan_payments'), (id, d) => _upsertIfNotPending('loan_payments', id, {
      'id': id,
      'loanId': d['loanId'] as String? ?? '',
      'farmerId': uid,
      'amount': _num(d['amount']),
      'date': d['date'] as String? ?? DateTime.now().toIso8601String(),
      'method': d['method'] as String?,
    }));

    _watch('farms', mine('farms'), (id, d) async {
      await _upsertIfNotPending('farms', id, {
      'id': id,
      'name': d['name'] as String? ?? '',
      'farmerId': d['farmerId'] as String? ?? '',
      'totalHectares': (d['totalHectares'] as num?)?.toDouble(),
      'region': d['region'] as String?,
      // Farms uploaded by older versions lack these; leave the phone's copy.
      if (d.containsKey('soilType')) 'soilType': d['soilType'] as String?,
      if (d.containsKey('waterSource')) 'waterSource': d['waterSource'] as String?,
      if (d.containsKey('latitude')) 'latitude': (d['latitude'] as num?)?.toDouble(),
      if (d.containsKey('longitude')) 'longitude': (d['longitude'] as num?)?.toDouble(),
      if (d.containsKey('address')) 'address': d['address'] as String?,
      if (d.containsKey('landTenure')) 'landTenure': d['landTenure'] as String?,
      'updatedAt': _time(d['updatedAt']),
      });
      await _restoreFields(id, d['crops']);
    });

    _watch('savings_transactions', mine('savings_transactions', 'memberId'),
        (id, d) => _upsertIfNotPending('savings_transactions', id, {
      'id': id,
      'groupId': d['groupId'] as String? ?? '',
      'memberId': d['memberId'] as String?,
      'memberName': d['memberName'] as String?,
      'type': d['type'] as String? ?? '',
      'amount': _num(d['amount']),
      'date': d['date'] as String? ?? '',
      'isConfirmed': _flag(d['isConfirmed']),
    }));

    _watch('diagnosis_results', mine('diagnosis_results'), (id, d) {
      final matches = d['matches'] as List<dynamic>? ?? [];
      final top = matches.isNotEmpty ? matches.first as Map : null;
      return _upsertIfNotPending('diagnosis_results', id, {
        'id': id,
        'imagePath': d['imagePath'] as String?,
        'type': d['type'] as String?,
        'timestamp': d['timestamp'] as String? ?? '',
        'topMatchName': top?['name'] as String?,
        'topMatchConfidence': (top?['confidence'] as num?)?.toDouble(),
        'topMatchSeverity': top?['severity'] as String?,
        'topMatchTreatment': top?['treatment'] as String?,
      });
    });

    // Agronomist replies are copied onto the farmer's local diagnosis record.
    _watch(
      'diagnosis_escalations',
      mine('diagnosis_escalations').where('status', isEqualTo: 'answered'),
      (id, d) async {
        final diagnosisId = d['diagnosisId'] as String?;
        if (diagnosisId == null) return;
        await db.update(
          'diagnosis_results',
          {'expertReply': d['reply'] as String?, 'repliedAt': _time(d['repliedAt'])},
          where: 'id = ?',
          whereArgs: [diagnosisId],
        );
      },
    );

    _watch('subsidy_applications', mine('subsidy_applications'),
        (id, d) => _upsertIfNotPending('subsidy_applications', id, {
      'id': id,
      'programId': d['programId'] as String? ?? '',
      'programName': d['programName'] as String?,
      'status': d['status'] as String? ?? 'submitted',
      'appliedAt': d['appliedDate'] as String?,
    }));

    _watch('notifications', mine('notifications'), (id, d) async {
      // Read state lives on this phone only, so a copy from the cloud must not
      // mark a notification unread again.
      final local = await db.query('notifications',
          columns: ['isRead'], where: 'id = ?', whereArgs: [id], limit: 1);
      await _upsertIfNotPending('notifications', id, {
        'id': id,
        'title': d['title'] as String? ?? '',
        'body': d['body'] as String? ?? '',
        'type': d['type'] as String? ?? '',
        'timestamp': _time(d['timestamp']) ?? DateTime.now().toIso8601String(),
        'isRead': local.isNotEmpty ? local.first['isRead'] : _flag(d['isRead']),
      });
    });

    _watch('farm_workers', mine('farm_workers'), (id, d) => _upsertIfNotPending('farm_workers', id, {
      'id': id,
      'farmId': d['farmId'] as String? ?? '',
      'name': d['name'] as String? ?? '',
      'role': d['role'] as String?,
      'dailyWage': _num(d['dailyWage']),
      'phone': d['phone'] as String?,
    }));

    _watch('farm_tasks', mine('farm_tasks'), (id, d) => _upsertIfNotPending('farm_tasks', id, {
      'id': id,
      'farmId': d['farmId'] as String? ?? '',
      'name': d['name'] as String? ?? '',
      'assignedWorkerId': d['assignedWorkerId'] as String?,
      'date': d['date'] as String? ?? DateTime.now().toIso8601String(),
      'status': d['status'] as String? ?? 'pending',
      'estimatedCost': _num(d['estimatedCost']),
    }));

    _watch('iot_sensors', mine('iot_sensors'), (id, d) => _upsertIfNotPending('iot_sensors', id, {
      'id': id,
      'farmId': d['farmId'] as String?,
      'name': d['name'] as String? ?? '',
      'type': d['type'] as String?,
      'status': d['status'] as String? ?? 'offline',
      'battery': (d['battery'] as num?)?.toInt() ?? 0,
      'currentValue': d['currentValue']?.toString(),
      'trend': d['trend'] as String?,
      'lastUpdated': _time(d['lastUpdated']) ?? DateTime.now().toIso8601String(),
    }));
  }

  /// Keeps the server-built home summary on this phone. If the server has no
  /// summary for this farmer yet, asks it to build one from their history.
  void _watchHome(String uid) {
    final ref = firestore.collection('users').doc(uid).collection('home').doc('current');
    _subs.add(ref.snapshots().listen(
      (snap) async {
        try {
          if (!snap.exists) {
            // A cached "missing" can just mean not loaded yet; only trust the server.
            if (kServerCommands && !snap.metadata.isFromCache && _rebuildRequested.add(uid)) {
              final day = DateTime.now().toUtc().toIso8601String().substring(0, 10);
              await SyncOutbox.add(
                db,
                id: 'home_rebuild_${uid}_$day',
                type: 'home_rebuild',
                payload: const {},
              );
            }
            return;
          }
          final model = HomeModel.fromDoc(snap.data() ?? const {});
          if (model == null) return;
          await HomeModelStore(db).save(uid, model);
          onPulled?.call();
        } catch (e) {
          debugPrint('FirestoreListener: home summary not applied: $e');
        }
      },
      onError: (Object e) => debugPrint('FirestoreListener: home listener stopped: $e'),
    ));
  }

  /// Attaches a listener and writes each added or changed document locally.
  void _watch(
    String name,
    Query<Map<String, dynamic>> query,
    Future<void> Function(String id, Map<String, dynamic> data) apply,
  ) {
    _subs.add(query.snapshots().listen(
      (snap) async {
        var changed = false;
        for (final change in snap.docChanges) {
          // Removals are ignored: a document leaving a query does not mean the
          // farmer's local record should go.
          if (change.type == DocumentChangeType.removed) continue;
          final data = change.doc.data();
          if (data == null) continue;
          try {
            await apply(change.doc.id, data);
            changed = true;
          } catch (e) {
            debugPrint('FirestoreListener: $name/${change.doc.id} not applied: $e');
          }
        }
        if (changed) onPulled?.call();
      },
      onError: (Object e) => debugPrint('FirestoreListener: $name listener stopped: $e'),
    ));
  }

  // ── Shared reference data ─────────────────────────────────────────

  bool _refreshing = false;

  /// Reads shared reference data. Also safe to call from pull-to-refresh.
  Future<void> refreshReference() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await Future.wait([
        _guard('loan_offers', _pullLoanOffers),
        _guard('farm_inputs', _pullFarmInputs),
        _guard('commodity_prices', _pullCommodityPrices),
        _guard('weather_alerts', _pullWeatherAlerts),
        _guard('forum_posts', _pullForumPosts),
        _guard('marketplace_products', _pullMarketplaceProducts),
      ]);
    } finally {
      _refreshing = false;
      onPulled?.call();
    }
  }

  Future<void> _guard(String name, Future<void> Function() pull) async {
    try {
      await pull();
    } catch (e) {
      debugPrint('FirestoreListener: could not read $name: $e');
    }
  }

  /// Offers are small and change rarely, so the whole set is mirrored.
  Future<void> _pullLoanOffers() async {
    final snap = await firestore.collection('loan_offers').get();
    final rows = <Map<String, Object?>>[
      for (final doc in snap.docs)
        {
          'id': doc.id,
          'lenderName': doc.data()['lenderName'] as String? ?? 'Lender',
          'lenderId': doc.data()['lenderId'] as String?,
          'interestRate': _num(doc.data()['interestRate']),
          'amount': _num(doc.data()['amount']),
          'repaymentPeriod': doc.data()['repaymentPeriod'] as String? ?? '',
          'monthlyPayment': _num(doc.data()['monthlyPayment']),
          'conditions': doc.data()['conditions'] as String? ?? '',
          'isRecommended': _flag(doc.data()['isRecommended']),
          'isSample': _flag(doc.data()['isSample']),
        },
    ];
    await LoanLocalDataSource(db).replaceOffers(rows);
  }

  Future<void> _pullFarmInputs() async {
    final snap = await firestore.collection('farm_inputs').get();
    for (final doc in snap.docs) {
      final d = doc.data();
      await _upsertIfNotPending('farm_inputs', doc.id, {
        'id': doc.id,
        'name': d['name'] as String? ?? '',
        'category': d['category'] as String?,
        'supplier': d['supplier'] as String?,
        'price': _num(d['price']),
        'bulkPrice': (d['bulkPrice'] as num?)?.toDouble(),
        'unit': d['unit'] as String?,
        'description': d['description'] as String?,
        'isVerified': _flag(d['isVerified']),
      });
    }
  }

  Future<void> _pullCommodityPrices() async {
    final snap = await firestore.collection('commodity_prices').get();
    for (final doc in snap.docs) {
      final d = doc.data();
      await _upsertIfNotPending('commodity_prices', doc.id, {
        'id': doc.id,
        'commodityName': d['commodityName'] as String? ?? '',
        'category': d['category'] as String?,
        'unit': d['unit'] as String?,
        'price': _num(d['price']),
        'previousPrice': _num(d['previousPrice']),
        'asOf': _dateText(d['asOf']),
        'source': d['source'] as String?,
        'basis': d['basis'] as String?,
        'fetchedAt': DateTime.now().toIso8601String(),
      });
    }
  }

  /// A date stored as a Firestore timestamp or as text, as ISO text.
  static String? _dateText(Object? v) {
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is String && v.isNotEmpty) return v;
    return null;
  }

  Future<void> _pullWeatherAlerts() async {
    final snap = await firestore.collection('weather_alerts').get();
    for (final doc in snap.docs) {
      final d = doc.data();
      await _upsertIfNotPending('weather_alerts', doc.id, {
        'id': doc.id,
        'title': d['title'] as String? ?? '',
        'description': d['description'] as String?,
        'severity': d['severity'] as String?,
        'region': d['region'] as String?,
        'fetchedAt': DateTime.now().toIso8601String(),
      });
    }
  }

  Future<void> _pullForumPosts() async {
    final snap = await firestore
        .collection('forum_posts')
        .orderBy('time', descending: true)
        .limit(20)
        .get();
    for (final doc in snap.docs) {
      final d = doc.data();
      await _upsertIfNotPending('forum_posts', doc.id, {
        'id': doc.id,
        'author': d['author'] as String? ?? 'Unknown',
        'region': d['region'] as String? ?? '',
        'title': d['title'] as String? ?? '',
        'content': d['content'] as String? ?? '',
        'replies': (d['replies'] as num?)?.toInt() ?? 0,
        'tagsData': d['tagsData'] as String? ?? '[]',
        'isAlert': _flag(d['isAlert']),
        'time': d['time'] as String? ?? DateTime.now().toIso8601String(),
      });
    }
  }

  /// Produce and products other farmers have listed, newest first, so buyers
  /// see real listings.
  Future<void> _pullMarketplaceProducts() async {
    final snap = await firestore
        .collection('marketplace_products')
        .orderBy('postedAt', descending: true)
        .limit(100)
        .get();
    for (final doc in snap.docs) {
      final d = doc.data();
      await _upsertIfNotPending('marketplace_products', doc.id, {
        'id': doc.id,
        'sellerId': d['sellerId'] as String? ?? '',
        'title': d['title'] as String? ?? '',
        'description': d['description'] as String? ?? '',
        'price': _num(d['price']),
        'category': d['category'] as String? ?? '',
        'imageUrls': jsonEncode(d['imageUrls'] ?? const []),
        'postedAt': _time(d['postedAt']) ?? DateTime.now().toIso8601String(),
      });
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────

  static double _num(Object? v) => (v as num?)?.toDouble() ?? 0.0;

  /// Firestore booleans arrive as bool from some writers and 0/1 from others.
  static int _flag(Object? v) => (v == true || v == 1) ? 1 : 0;

  static String? _time(Object? v) {
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is String) return v;
    return null;
  }

  final Map<String, Set<String>> _columnCache = {};

  Future<Set<String>> _columnsOf(String table) async {
    final cached = _columnCache[table];
    if (cached != null) return cached;
    final cols = (await db.rawQuery('PRAGMA table_info($table)'))
        .map((r) => r['name'] as String)
        .toSet();
    return _columnCache[table] = cols;
  }

  /// Inserts or updates [data] in [table] for [id], respecting pending local
  /// edits. Only columns the table has are written, and a table with no
  /// `isSynced` column (reference data such as prices and notifications) has
  /// nothing pending, so the cloud copy always wins. Writing a column the
  /// table lacks used to throw and the whole read was silently skipped.
  /// Fields are stored inside the farm document. On a new phone they are put back,
  /// including planting date and boundary, unless a change to the field is still waiting here.
  Future<void> _restoreFields(String farmId, Object? crops) async {
    if (crops is! List) return;
    for (final c in crops) {
      if (c is! Map) continue;
      final fieldId = c['id'] as String?;
      if (fieldId == null) continue;
      final boundary = FieldBoundary.fromList(c['boundary'] as List<dynamic>?);
      await _upsertIfNotPending('farm_fields', fieldId, {
        'id': fieldId,
        'farmId': farmId,
        'name': c['name'] as String? ?? '',
        'hectares': (c['areHectares'] as num?)?.toDouble(),
        'currentCrop': c['cropName'] as String?,
        'season': c['season'] as String?,
        'status': c['status'] as String?,
        'yieldTonnes': (c['expectedYield'] as num?)?.toDouble(),
        'plantedDate': c['plantedDate'] as String?,
        'boundaryJson': boundary.points.isEmpty ? null : boundary.toJsonText(),
      });
    }
  }

  Future<void> _upsertIfNotPending(
    String table,
    String id,
    Map<String, dynamic> data,
  ) async {
    final cols = await _columnsOf(table);
    if (cols.isEmpty) return;
    final row = {
      for (final e in data.entries)
        if (cols.contains(e.key)) e.key: e.value,
    };

    if (!cols.contains('isSynced')) {
      await db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
      return;
    }

    final existing = await db.query(
      table,
      columns: ['isSynced'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (existing.isEmpty) {
      await db.insert(
        table,
        {...row, 'isSynced': 1},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else if ((existing.first['isSynced'] as int? ?? 0) == 1) {
      await db.update(
        table,
        {...row, 'isSynced': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  void _stopAll() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _referenceTimer?.cancel();
    _referenceTimer = null;
  }

  void dispose() {
    _authSub?.cancel();
    _stopAll();
  }
}
