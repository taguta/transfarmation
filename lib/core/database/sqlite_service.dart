
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class SqliteService {
  /// Current schema version. Bump this together with a new `_migrateToVn`.
  static const schemaVersion = 22;

  static Future<Database> init() async =>
      openAt(join(await getDatabasesPath(), 'agrolink.db'));

  /// Opens (creating or upgrading) the database at [path]. Split from [init]
  /// so tests can run the real migrations against a temporary file.
  static Future<Database> openAt(String path) {
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: (db, version) async {
        await _createAllTables(db);
        await _migrateToV4(db);
        await _migrateToV5(db);
        await _migrateToV6(db);
        await _migrateToV7(db);
        await _migrateToV8(db);
        await _migrateToV9(db);
        await _migrateToV10(db);
        await _migrateToV11(db);
        await _migrateToV12(db);
        await _migrateToV13(db);
        await _migrateToV14(db);
        await _migrateToV15(db);
        await _migrateToV16(db);
        await _migrateToV17(db);
        await _migrateToV18(db);
        await _migrateToV19(db);
        await _migrateToV20(db);
        await _migrateToV21(db);
        await _migrateToV22(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(db);
        }
        if (oldVersion < 3) {
          await _migrateToV3(db);
        }
        if (oldVersion < 4) {
          await _migrateToV4(db);
        }
        if (oldVersion < 5) {
          await _migrateToV5(db);
        }
        if (oldVersion < 6) {
          await _migrateToV6(db);
        }
        if (oldVersion < 7) {
          await _migrateToV7(db);
        }
        if (oldVersion < 8) {
          await _migrateToV8(db);
        }
        if (oldVersion < 9) {
          await _migrateToV9(db);
        }
        if (oldVersion < 10) {
          await _migrateToV10(db);
        }
        if (oldVersion < 11) {
          await _migrateToV11(db);
        }
        if (oldVersion < 12) {
          await _migrateToV12(db);
        }
        if (oldVersion < 13) {
          await _migrateToV13(db);
        }
        if (oldVersion < 14) {
          await _migrateToV14(db);
        }
        if (oldVersion < 15) {
          await _migrateToV15(db);
        }
        if (oldVersion < 16) {
          await _migrateToV16(db);
        }
        if (oldVersion < 17) {
          await _migrateToV17(db);
        }
        if (oldVersion < 18) {
          await _migrateToV18(db);
        }
        if (oldVersion < 19) {
          await _migrateToV19(db);
        }
        if (oldVersion < 20) {
          await _migrateToV20(db);
        }
        if (oldVersion < 21) {
          await _migrateToV21(db);
        }
        if (oldVersion < 22) {
          await _migrateToV22(db);
        }
      },
    );
  }

  static Future<void> _createAllTables(Database db) async {
    // --- v1 tables ---
    await db.execute('''
      CREATE TABLE loans(
        id TEXT PRIMARY KEY,
        farmerId TEXT,
        amount REAL,
        status TEXT,
        createdAt TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE loan_offers(
        id TEXT PRIMARY KEY,
        lenderName TEXT NOT NULL,
        interestRate REAL NOT NULL,
        amount REAL NOT NULL,
        repaymentPeriod TEXT NOT NULL,
        monthlyPayment REAL NOT NULL,
        conditions TEXT NOT NULL,
        isRecommended INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue(
        id TEXT PRIMARY KEY,
        type TEXT,
        payload TEXT,
        retryCount INTEGER DEFAULT 0,
        lastAttemptedAt TEXT
      )
    ''');

    // --- v2 tables ---
    await _createV2Tables(db);
  }

  static Future<void> _createV2Tables(Database db) async {
    // ─── Farms ────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farms(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        farmerId TEXT NOT NULL,
        totalHectares REAL,
        region TEXT,
        soilType TEXT,
        waterSource TEXT,
        latitude REAL,
        longitude REAL,
        address TEXT,
        isSynced INTEGER DEFAULT 0,
        updatedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS farm_fields(
        id TEXT PRIMARY KEY,
        farmId TEXT NOT NULL,
        name TEXT NOT NULL,
        hectares REAL,
        currentCrop TEXT,
        season TEXT,
        status TEXT,
        yieldTonnes REAL,
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (farmId) REFERENCES farms(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS field_expenses(
        id TEXT PRIMARY KEY,
        fieldId TEXT NOT NULL,
        category TEXT NOT NULL,
        description TEXT,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (fieldId) REFERENCES farm_fields(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS livestock_records(
        id TEXT PRIMARY KEY,
        farmId TEXT NOT NULL,
        type TEXT NOT NULL,
        tagNumber TEXT,
        name TEXT,
        breed TEXT,
        sex TEXT,
        dateOfBirth TEXT,
        weight REAL,
        status TEXT DEFAULT 'active',
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (farmId) REFERENCES farms(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS vet_events(
        id TEXT PRIMARY KEY,
        livestockId TEXT NOT NULL,
        type TEXT NOT NULL,
        description TEXT,
        date TEXT NOT NULL,
        administeredBy TEXT,
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (livestockId) REFERENCES livestock_records(id) ON DELETE CASCADE
      )
    ''');

    // ─── Savings Groups ───────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_groups(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        contributionAmount REAL,
        frequency TEXT,
        memberCount INTEGER,
        totalSaved REAL DEFAULT 0,
        nextPayoutDate TEXT,
        nextPayoutMember TEXT,
        createdAt TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_transactions(
        id TEXT PRIMARY KEY,
        groupId TEXT NOT NULL,
        memberId TEXT,
        memberName TEXT,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        isConfirmed INTEGER DEFAULT 0,
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (groupId) REFERENCES savings_groups(id) ON DELETE CASCADE
      )
    ''');

    // ─── Cooperatives & Group Orders ──────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cooperatives(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        region TEXT,
        memberCount INTEGER,
        category TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_orders(
        id TEXT PRIMARY KEY,
        cooperativeId TEXT NOT NULL,
        productName TEXT NOT NULL,
        supplier TEXT,
        unitPrice REAL,
        bulkPrice REAL,
        minimumQuantity INTEGER,
        currentQuantity INTEGER DEFAULT 0,
        unit TEXT,
        deadline TEXT,
        status TEXT DEFAULT 'open',
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (cooperativeId) REFERENCES cooperatives(id) ON DELETE CASCADE
      )
    ''');

    // ─── Contracts ────────────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farming_contracts(
        id TEXT PRIMARY KEY,
        buyerName TEXT NOT NULL,
        buyerType TEXT,
        commodity TEXT NOT NULL,
        pricePerUnit REAL,
        unit TEXT,
        minQuantity INTEGER,
        season TEXT,
        region TEXT,
        requirements TEXT,
        buyerProvides TEXT,
        deadline TEXT,
        status TEXT DEFAULT 'open',
        isSynced INTEGER DEFAULT 0
      )
    ''');

    // ─── Weather Alerts (cached) ──────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS weather_alerts(
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        severity TEXT,
        region TEXT,
        validFrom TEXT,
        validTo TEXT,
        actionAdvice TEXT,
        fetchedAt TEXT
      )
    ''');

    // ─── Diagnosis History ────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS diagnosis_results(
        id TEXT PRIMARY KEY,
        imagePath TEXT,
        type TEXT,
        timestamp TEXT NOT NULL,
        topMatchName TEXT,
        topMatchConfidence REAL,
        topMatchSeverity TEXT,
        topMatchTreatment TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    // ─── Farm Inputs (cached catalogue) ───────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farm_inputs(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT,
        supplier TEXT,
        price REAL,
        bulkPrice REAL,
        unit TEXT,
        description TEXT,
        isVerified INTEGER DEFAULT 0,
        imageUrl TEXT,
        updatedAt TEXT
      )
    ''');

    // ─── Subsidy Applications ─────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subsidy_applications(
        id TEXT PRIMARY KEY,
        programId TEXT NOT NULL,
        programName TEXT,
        status TEXT DEFAULT 'submitted',
        appliedAt TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    // ─── Commodity Prices (cached) ────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS commodity_prices(
        id TEXT PRIMARY KEY,
        commodityName TEXT NOT NULL,
        category TEXT,
        unit TEXT,
        price REAL,
        previousPrice REAL,
        fetchedAt TEXT
      )
    ''');

    // ─── Notifications ──────────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notifications(
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        type TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        isRead INTEGER DEFAULT 0,
        actionRoute TEXT
      )
    ''');

    // ─── Farm Profile ───────────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farm_profile(
        id TEXT PRIMARY KEY,
        data TEXT NOT NULL
      )
    ''');

    // ─── Marketplace Listings ────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS marketplace_listings(
        id TEXT PRIMARY KEY,
        produceName TEXT NOT NULL,
        category TEXT NOT NULL,
        quantity REAL NOT NULL,
        pricePerUnit REAL NOT NULL,
        location TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    // ─── Indexes ──────────────────────────────────────────
    await db.execute('CREATE INDEX IF NOT EXISTS idx_farm_fields_farmId ON farm_fields(farmId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_field_expenses_fieldId ON field_expenses(fieldId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_livestock_farmId ON livestock_records(farmId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_vet_events_livestockId ON vet_events(livestockId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_savings_tx_groupId ON savings_transactions(groupId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_group_orders_coopId ON group_orders(cooperativeId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_sync_queue_type ON sync_queue(type)');
  }

  static Future<void> _migrateToV3(Database db) async {
    await db.execute(
      'ALTER TABLE sync_queue ADD COLUMN lastAttemptedAt TEXT',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_metadata(
        collection TEXT PRIMARY KEY,
        lastSyncAt TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _migrateToV4(Database db) async {
    // ─── Labor Management ──────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farm_workers(
        id TEXT PRIMARY KEY,
        farmId TEXT NOT NULL,
        name TEXT NOT NULL,
        role TEXT,
        dailyWage REAL,
        phone TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');
    
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farm_tasks(
        id TEXT PRIMARY KEY,
        farmId TEXT NOT NULL,
        name TEXT NOT NULL,
        assignedWorkerId TEXT,
        date TEXT,
        status TEXT DEFAULT 'pending',
        estimatedCost REAL,
        isSynced INTEGER DEFAULT 0,
        FOREIGN KEY (assignedWorkerId) REFERENCES farm_workers(id) ON DELETE SET NULL
      )
    ''');

    // ─── IoT Devices ───────────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS iot_sensors(
        id TEXT PRIMARY KEY,
        farmId TEXT,
        name TEXT NOT NULL,
        type TEXT,
        status TEXT,
        battery INTEGER,
        currentValue TEXT,
        trend TEXT,
        lastUpdated TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    // ─── Community Forum ───────────────────────────────────
    await db.execute('''
      CREATE TABLE IF NOT EXISTS forum_posts(
        id TEXT PRIMARY KEY,
        author TEXT,
        region TEXT,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        replies INTEGER DEFAULT 0,
        tagsData TEXT,
        isAlert INTEGER DEFAULT 0,
        time TEXT NOT NULL,
        isSynced INTEGER DEFAULT 0
      )
    ''');
  }

  static Future<void> _migrateToV5(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS service_partners(
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        subtitle TEXT,
        iconCode TEXT,
        colorHex TEXT,
        route TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS marketplace_products(
        id TEXT PRIMARY KEY,
        sellerId TEXT,
        title TEXT NOT NULL,
        description TEXT,
        price REAL NOT NULL,
        category TEXT,
        imageUrls TEXT,
        postedAt TEXT NOT NULL,
        isSynced INTEGER DEFAULT 0
      )
    ''');
  }

  static Future<void> _migrateToV6(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS experts(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        specialization TEXT NOT NULL,
        rating REAL,
        reviewsCount INTEGER,
        consultationFee REAL,
        isAvailable INTEGER DEFAULT 1
      )
    ''');
    
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookings(
        id TEXT PRIMARY KEY,
        expertId TEXT NOT NULL,
        slot TEXT NOT NULL,
        status TEXT,
        updatedAt TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');
  }

  /// Ledger entries from one sale share a group so they stay consistent.
  /// The weather data source reads and writes `type`, `timestamp` and
  /// `isSynced`, which the original table never had, so the Weather screen
  /// failed on every database.
  static Future<void> _migrateToV14(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(weather_alerts)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in ['type TEXT', 'timestamp TEXT', 'isSynced INTEGER DEFAULT 0']) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE weather_alerts ADD COLUMN $c');
      }
    }
  }

  /// How the farmer says they hold the land.
  static Future<void> _migrateToV22(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(farms)'))
        .map((r) => r['name'] as String)
        .toSet();
    if (!cols.contains('landTenure')) {
      await db.execute('ALTER TABLE farms ADD COLUMN landTenure TEXT');
    }
  }

  /// Buyers' offers on produce listings, for both the buyer and the seller.
  static Future<void> _migrateToV21(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS marketplace_offers(
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        productTitle TEXT,
        sellerId TEXT NOT NULL,
        buyerId TEXT NOT NULL,
        buyerName TEXT,
        listedPrice REAL,
        offeredPrice REAL NOT NULL,
        message TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        createdAt TEXT NOT NULL,
        respondedAt TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_offers_seller ON marketplace_offers(sellerId)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_offers_buyer ON marketplace_offers(buyerId)');
  }

  /// A field carries the date its crop was planted (the crop calendar counts from
  /// it) and the outline the farmer walked with GPS.
  static Future<void> _migrateToV20(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(farm_fields)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in ['plantedDate TEXT', 'boundaryJson TEXT']) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE farm_fields ADD COLUMN $c');
      }
    }
  }

  /// A price carries the date it applies to and where it came from, so the app
  /// never shows an old price as if it were today's.
  static Future<void> _migrateToV19(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(commodity_prices)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in ['asOf TEXT', 'source TEXT', 'basis TEXT']) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE commodity_prices ADD COLUMN $c');
      }
    }
  }

  /// The server-built home summary (cash in, cash out, what is owed), kept so
  /// the home screen has figures offline. Money is whole cents.
  static Future<void> _migrateToV18(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS home_model(
        farmerId TEXT PRIMARY KEY,
        cashInCents INTEGER NOT NULL DEFAULT 0,
        cashOutCents INTEGER NOT NULL DEFAULT 0,
        debtCents INTEGER NOT NULL DEFAULT 0,
        activeLoans INTEGER NOT NULL DEFAULT 0,
        entries INTEGER NOT NULL DEFAULT 0,
        version INTEGER NOT NULL DEFAULT 0,
        updatedAt TEXT
      )
    ''');
  }

  /// Ledger lines are voided instead of deleted once they reach the cloud, and
  /// the sync queue keeps the last error so the sync screen can show it.
  static Future<void> _migrateToV17(Database db) async {
    Future<void> addColumn(String table, String column) async {
      final cols = (await db.rawQuery('PRAGMA table_info($table)'))
          .map((r) => r['name'] as String)
          .toSet();
      if (cols.isEmpty) return;
      if (!cols.contains(column.split(' ').first)) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column');
      }
    }

    await addColumn('ledger_entries', 'voidedAt TEXT');
    await addColumn('sync_queue', 'lastError TEXT');
  }

  /// A farmer's per-recipient choices about who may see which of their data.
  static Future<void> _migrateToV16(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS data_shares(
        id TEXT PRIMARY KEY,
        farmerId TEXT NOT NULL,
        recipientName TEXT NOT NULL,
        recipientId TEXT,
        scope TEXT NOT NULL,
        grantedAt TEXT NOT NULL,
        revokedAt TEXT,
        consentVersion TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_data_shares_farmer ON data_shares(farmerId)');
  }

  /// Payments the farmer records against a loan.
  static Future<void> _migrateToV15(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS loan_payments(
        id TEXT PRIMARY KEY,
        loanId TEXT NOT NULL,
        farmerId TEXT,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        method TEXT,
        isSynced INTEGER DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_loan_payments_loan ON loan_payments(loanId)');
  }

  static Future<void> _migrateToV13(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(ledger_entries)'))
        .map((r) => r['name'] as String)
        .toSet();
    if (!cols.contains('groupId')) {
      await db.execute('ALTER TABLE ledger_entries ADD COLUMN groupId TEXT');
    }
  }

  /// Offers now come from verified lenders; demo offers are flagged as samples.
  static Future<void> _migrateToV12(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(loan_offers)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in ['isSample INTEGER DEFAULT 0', 'lenderId TEXT']) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE loan_offers ADD COLUMN $c');
      }
    }
  }

  /// Loans kept only an amount; a lender needs the whole application.
  static Future<void> _migrateToV11(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(loans)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in [
      'farmName TEXT',
      'province TEXT',
      'farmSize REAL',
      'cropType TEXT',
      'farmingType TEXT',
      'purpose TEXT',
      'repaymentPeriod TEXT',
      'amountRepaid REAL DEFAULT 0',
      'lenderName TEXT',
      'decisionNote TEXT',
      'planSummary TEXT',
    ]) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE loans ADD COLUMN $c');
      }
    }
  }

  /// Stores the agronomist's reply next to the diagnosis it answers.
  static Future<void> _migrateToV10(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(diagnosis_results)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in ['expertReply TEXT', 'repliedAt TEXT']) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE diagnosis_results ADD COLUMN $c');
      }
    }
  }

  /// Adds the columns the diagnosis code already writes (the original table
  /// lacked them, so saving a diagnosis failed) plus symptom/escalation data.
  static Future<void> _migrateToV9(Database db) async {
    final cols = (await db.rawQuery('PRAGMA table_info(diagnosis_results)'))
        .map((r) => r['name'] as String)
        .toSet();
    for (final c in [
      'subjectName TEXT',
      'notes TEXT',
      'matchCount INTEGER',
      'symptoms TEXT',
      'escalatedAt TEXT',
      'topMatchDescription TEXT',
    ]) {
      if (!cols.contains(c.split(' ').first)) {
        await db.execute('ALTER TABLE diagnosis_results ADD COLUMN $c');
      }
    }
  }

  static Future<void> _migrateToV8(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS feasibility_plans(
        id TEXT PRIMARY KEY,
        farmerId TEXT NOT NULL,
        crop TEXT NOT NULL,
        data TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        isSynced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ledger_entries(
        id TEXT PRIMARY KEY,
        farmerId TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT,
        amount REAL NOT NULL,
        note TEXT,
        date TEXT NOT NULL,
        isSynced INTEGER DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_ledger_date ON ledger_entries(date)');
  }

  static Future<void> _migrateToV7(Database db) async {
    // Ensures sync_metadata is created for new installs that missed it
    // because _migrateToV3 was removed from onCreate
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_metadata(
        collection TEXT PRIMARY KEY,
        lastSyncAt TEXT NOT NULL
      )
    ''');
  }
}
