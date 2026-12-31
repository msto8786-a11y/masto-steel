import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'core/network/dio_client.dart';
import 'core/notifications/masto_notification_service.dart';
import 'core/sync/connectivity_service.dart';
import 'core/theme/masto_theme.dart';
import 'data/local/app_database.dart' hide Material;
import 'data/repositories/masto_repositories.dart';
import 'data/sync/sync_engine.dart';
import 'features/accountant/accountant_screen.dart';
import 'features/admin/admin_screen.dart';
import 'features/archive/internal_archive_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/invoices/invoice_creator.dart';
import 'features/keeper/customer_coils_screen.dart';
import 'features/keeper/invoices_screen.dart';
import 'features/keeper/keeper_dashboard_screen.dart';
import 'features/keeper/ledger_screen.dart';
import 'features/keeper/movement_form_screen.dart';
import 'features/keeper/qr_screen.dart';
import 'features/keeper/returns_screen.dart';
import 'features/keeper/rolling_screen.dart';
import 'features/keeper/services_and_inventory_screens.dart';
import 'features/keeper/transfers_screen.dart';
import 'features/manager/manager_screen.dart';
import 'features/modifier/modifier_screen.dart';
import 'features/sync/sync_queue_screen.dart';
import 'features/tools/party_statement_screen.dart';
import 'features/tools/steel_calculator_screen.dart';

const _sessionKey = 'masto_session';
const _themeKey = 'masto_theme';

class StaffSession {
  const StaffSession({
    required this.userId,
    required this.fullName,
    required this.role,
    required this.warehouseId,
    required this.warehouseName,
  });

  final String userId;
  final String fullName;
  final String role; // keeper | accountant | manager | admin | modifier
  final String warehouseId;
  final String warehouseName;

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'full_name': fullName,
        'role': role,
        'warehouse_id': warehouseId,
        'warehouse_name': warehouseName,
      };

  factory StaffSession.fromJson(Map<String, dynamic> json) => StaffSession(
        userId: json['user_id']?.toString() ?? '',
        fullName: json['full_name']?.toString() ?? 'مستخدم',
        role: json['role']?.toString() ?? 'keeper',
        warehouseId: json['warehouse_id']?.toString() ?? '',
        warehouseName: json['warehouse_name']?.toString() ?? 'المستودع',
      );
}

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final dioClientProvider = Provider<DioClient>(
  (ref) => DioClient(storage: ref.watch(secureStorageProvider)),
);

final connectivityProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    db: ref.watch(databaseProvider),
    dio: ref.watch(dioClientProvider),
    connectivity: ref.watch(connectivityProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final notificationServiceProvider = Provider<MastoNotificationService>(
  (ref) => MastoNotificationService(),
);

final roleAlertWatcherProvider = Provider<MastoRoleAlertWatcher>((ref) {
  final watcher = MastoRoleAlertWatcher(
    db: ref.watch(databaseProvider),
    notifications: ref.watch(notificationServiceProvider),
  );
  ref.onDispose(() => unawaited(watcher.stop()));
  return watcher;
});

final movementRepoProvider = Provider<MovementRepository>(
  (ref) => MovementRepository(ref.watch(databaseProvider), ref.watch(syncEngineProvider)),
);

final directoryRepoProvider = Provider<DirectoryRepository>(
  (ref) => DirectoryRepository(ref.watch(databaseProvider), ref.watch(syncEngineProvider)),
);

final materialsRepoProvider = Provider<MaterialsRepository>(
  (ref) => MaterialsRepository(ref.watch(databaseProvider), ref.watch(syncEngineProvider)),
);

final attachmentRepoProvider = Provider<AttachmentRepository>(
  (ref) => AttachmentRepository(ref.watch(databaseProvider), ref.watch(syncEngineProvider)),
);

final syncStateStreamProvider = StreamProvider<NetworkSyncState>(
  (ref) => ref.watch(connectivityProvider).stateStream,
);

final pendingQueueCountProvider = StreamProvider<int>(
  (ref) => ref.watch(databaseProvider).watchPendingQueueCount(),
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MastoSteelApp()));
}

class MastoSteelApp extends ConsumerWidget {
  const MastoSteelApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(syncEngineProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'مسطو ستيل',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: MastoTheme.light(),
      darkTheme: MastoTheme.dark(),
      themeMode: themeMode,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const _AppGate(),
    );
  }
}

class _AppGate extends ConsumerStatefulWidget {
  const _AppGate();

  @override
  ConsumerState<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<_AppGate> {
  StaffSession? _session;
  bool _loading = true;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    _restoreState();
  }

  Future<void> _restoreState() async {
    final storage = ref.read(secureStorageProvider);
    try {
      final savedTheme = await storage.read(key: _themeKey);
      if (savedTheme == 'light') {
        ref.read(themeModeProvider.notifier).state = ThemeMode.light;
      } else {
        ref.read(themeModeProvider.notifier).state = ThemeMode.dark;
      }
      final raw = await storage.read(key: _sessionKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final restored = StaffSession.fromJson(decoded);
        final scopedWh = (restored.role == 'admin' || restored.role == 'modifier') ? null : restored.warehouseId;
        ref.read(syncEngineProvider).setScopedWarehouse(scopedWh);
        if (mounted) setState(() => _session = restored);
        // بدء مراقبة إشعارات الهاتف للمدير والمحاسب ثم مزامنة البيانات
        unawaited(() async {
          await ref.read(roleAlertWatcherProvider).start(role: restored.role, warehouseId: scopedWh);
          await ref.read(dioClientProvider).refreshAccessToken();
          await ref.read(syncEngineProvider).syncNow(force: true);
        }());
      }
    } catch (_) {
      // تجاهل الجلسة التالفة وإظهار شاشة الدخول
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleTheme() async {
    final current = ref.read(themeModeProvider);
    final next = current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    ref.read(themeModeProvider.notifier).state = next;
    await ref.read(secureStorageProvider).write(
          key: _themeKey,
          value: next == ThemeMode.light ? 'light' : 'dark',
        );
  }

  Future<void> _logout() async {
    final pending = await ref.read(databaseProvider).watchPendingQueueCount().first;
    if (pending > 0 && mounted) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تنبيه: عمليات لم تُرفع بعد'),
          content: Text('يوجد $pending عملية محفوظة محلياً لم تتزامن مع السيرفر بعد. الخروج الآن سيمسح الكاش المحلي.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: const Text('إلغاء')),
            OutlinedButton(onPressed: () => Navigator.pop(ctx, 'sync'), child: const Text('مزامنة الآن')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, 'force'), child: const Text('خروج على أي حال')),
          ],
        ),
      );
      if (choice == null || choice == 'cancel') return;
      if (choice == 'sync') {
        await ref.read(syncEngineProvider).syncNow(force: true);
        return;
      }
    }
    final storage = ref.read(secureStorageProvider);
    await ref.read(roleAlertWatcherProvider).stop();
    ref.read(syncEngineProvider).setScopedWarehouse(null);
    await ref.read(databaseProvider).clearAccountScopedCache();
    await storage.delete(key: 'access_token');
    await storage.delete(key: 'refresh_token');
    await storage.delete(key: _sessionKey);
    if (mounted) setState(() => _session = null);
  }

  Future<String?> _login(String pin, String token) async {
    final dio = ref.read(dioClientProvider);
    final storage = ref.read(secureStorageProvider);
    String email = 'pin-$pin@masto.local';
    String password = '$pin::$token';

    try {
      // 1) تهيئة/تحديث حساب الدخول للموظفين الجدد عبر مسار الـ VPS أولاً (مطابق لـ pinLogin بالموقع)
      try {
        final prep = await dio.webPost('/api/mobile/pin-login', {'pin': pin, 'token': token}, skipAuth: true);
        if (prep.data is Map) {
          final map = prep.data as Map;
          if (map['ok'] == false) {
            return map['error']?.toString() ?? 'رمز الدخول أو رمز الأمان غير صحيح';
          }
          if (map['ok'] == true) {
            email = map['email']?.toString() ?? email;
            password = map['password']?.toString() ?? password;
          }
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
          final data = e.response?.data;
          if (data is Map && data['error'] != null) return data['error'].toString();
          return 'رمز الدخول أو رمز الأمان غير صحيح';
        }
        // إذا كان المسار غير منشور بعد نكمل مباشرةً إلى Supabase Auth
      } catch (_) {}

      // 2) تسجيل الدخول الفعلي في Supabase Auth وحفظ access_token + refresh_token
      final res = await dio.dio.post<Map<String, dynamic>>(
        '/auth/v1/token',
        queryParameters: const {'grant_type': 'password'},
        data: {'email': email, 'password': password},
      );
      final data = res.data ?? {};
      final accessToken = data['access_token']?.toString() ?? '';
      final refreshToken = data['refresh_token']?.toString() ?? '';
      final userMap = Map<String, dynamic>.from((data['user'] as Map?) ?? {});
      final userId = userMap['id']?.toString() ?? '';
      if (accessToken.isEmpty || userId.isEmpty) {
        return 'رمز الدخول أو رمز الأمان غير صحيح';
      }

      await storage.write(key: 'access_token', value: accessToken);
      if (refreshToken.isNotEmpty) {
        await storage.write(key: 'refresh_token', value: refreshToken);
      }

      final roleRes = await dio.getTable(
        'user_roles',
        select: 'role,full_name,warehouse_id',
        query: {'user_id': 'eq.$userId', 'limit': 1},
      );
      final roleRows = (roleRes.data as List?) ?? [];
      if (roleRows.isEmpty) {
        await storage.delete(key: 'access_token');
        await storage.delete(key: 'refresh_token');
        return 'لا يوجد دور مفعّل لهذا الحساب';
      }

      final roleRow = Map<String, dynamic>.from(roleRows.first as Map);
      final role = roleRow['role']?.toString() ?? '';
      final fullName = roleRow['full_name']?.toString() ?? 'مستخدم';
      final warehouseId = roleRow['warehouse_id']?.toString() ?? '';
      String warehouseName = 'المستودع';

      if (warehouseId.isNotEmpty) {
        try {
          final whRes = await dio.getTable(
            'warehouses',
            select: 'name',
            query: {'id': 'eq.$warehouseId', 'limit': 1},
          );
          final whRows = (whRes.data as List?) ?? [];
          if (whRows.isNotEmpty) {
            warehouseName = (whRows.first as Map)['name']?.toString() ?? warehouseName;
          }
        } catch (_) {}
      }

      final session = StaffSession(
        userId: userId,
        fullName: fullName,
        role: role,
        warehouseId: warehouseId,
        warehouseName: warehouseName,
      );
      await ref.read(databaseProvider).clearAccountScopedCache();
      final scopedWh = (role == 'admin' || role == 'modifier') ? null : warehouseId;
      ref.read(syncEngineProvider).setScopedWarehouse(scopedWh);
      await storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));
      if (mounted) setState(() => _session = session);
      await ref.read(syncEngineProvider).syncNow(force: true);
      await ref.read(roleAlertWatcherProvider).start(role: role, warehouseId: scopedWh);
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 400 || e.response?.statusCode == 401) {
        return 'رمز الدخول أو رمز الأمان غير صحيح';
      }
      return 'تعذّر الاتصال بالسيرفر، تأكد من الإنترنت للمرة الأولى';
    } catch (_) {
      return 'حدث خطأ غير متوقع، حاول مرة أخرى';
    }
  }

  void _push(Widget screen) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || !_splashDone) {
      return MastoSplashScreen(
        onFinished: () {
          if (mounted) setState(() => _splashDone = true);
        },
      );
    }

    final session = _session;
    if (session == null) {
      return LoginScreen(onSubmit: _login);
    }

    final db = ref.watch(databaseProvider);
    final dio = ref.watch(dioClientProvider);
    final syncEngine = ref.watch(syncEngineProvider);
    final syncState = ref.watch(syncStateStreamProvider).valueOrNull ?? NetworkSyncState.online;
    final pendingCount = ref.watch(pendingQueueCountProvider).valueOrNull ?? 0;
    final movementRepo = ref.watch(movementRepoProvider);
    final directoryRepo = ref.watch(directoryRepoProvider);
    final materialsRepo = ref.watch(materialsRepoProvider);
    final attachmentRepo = ref.watch(attachmentRepoProvider);

    void openReturns({required bool canRecord}) => _push(
          ReturnsScreen(
            db: db,
            syncEngine: syncEngine,
            warehouseId: session.warehouseId,
            canRecord: canRecord,
            dio: dio,
            currentUserId: session.userId,
            currentRole: session.role,
          ),
        );

    void openInvoices({required bool canViewPrices}) async {
      final wh = session.warehouseId.isEmpty
          ? null
          : await (db.select(db.warehouses)..where((t) => t.id.equals(session.warehouseId))).getSingleOrNull();
      final phones = (wh?.invoicePhones ?? '')
          .split(RegExp(r'[|,،\n]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (!mounted) return;
      _push(
        InvoicesScreen(
          db: db,
          dio: dio,
          canViewPrices: canViewPrices,
          warehouseName: session.warehouseName,
          warehouseAddress: (wh?.invoiceAddress.isNotEmpty ?? false)
              ? wh!.invoiceAddress
              : 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
          warehousePhones: phones.isNotEmpty
              ? phones
              : const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'],
          warehouseFooterNote: wh?.invoiceFooterNote ?? '',
        ),
      );
    }

    void openRolling() => _push(
          RollingScreen(
            db: db,
            dio: dio,
            syncEngine: syncEngine,
            warehouseId: session.warehouseId,
          ),
        );

    void openQr() => _push(
          QrScreen(
            db: db,
            dio: dio,
            currentUserId: session.userId,
            currentRole: session.role,
          ),
        );
    void openInventory() => _push(
          InventoryScreen(
            db: db,
            warehouseId: session.role == 'admin' ? null : session.warehouseId,
            dio: dio,
            currentUserId: session.userId,
            currentRole: session.role,
          ),
        );

    void openTransfers() => _push(
          TransfersScreen(
            db: db,
            dio: dio,
            directoryRepo: directoryRepo,
            materialsRepo: materialsRepo,
            currentWarehouseId: session.warehouseId,
            isAdmin: session.role == 'admin',
            syncEngine: syncEngine,
          ),
        );

    void openSyncQueue() => _push(
          SyncQueueScreen(
            db: db,
            syncEngine: syncEngine,
            syncState: syncState,
          ),
        );

    void openLedger() => _push(
          LedgerScreen(
            warehouseId: session.warehouseId,
            movementRepo: movementRepo,
            attachmentRepo: attachmentRepo,
            dio: dio,
            currentUserId: session.userId,
            currentRole: session.role,
            onCreateInvoiceFromExports: (exports) async {
              final wh = session.warehouseId.isEmpty
                  ? null
                  : await (db.select(db.warehouses)..where((t) => t.id.equals(session.warehouseId))).getSingleOrNull();
              final phones = (wh?.invoicePhones ?? '')
                  .split(RegExp(r'[|,،\n]'))
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              if (!context.mounted) return;
              await LedgerInvoiceCreator.openDialog(
                context: context,
                db: db,
                syncEngine: syncEngine,
                warehouseId: session.warehouseId,
                selectedExports: exports,
                footerAddress: (wh?.invoiceAddress.isNotEmpty ?? false)
                    ? wh!.invoiceAddress
                    : 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
                footerPhones: phones.isNotEmpty
                    ? phones
                    : const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'],
                footerNote: wh?.invoiceFooterNote ?? '',
              );
            },
          ),
        );

    void openImport() => _push(
          MovementFormScreen(
            isImport: true,
            warehouseId: session.warehouseId,
            userId: session.userId,
            userName: session.fullName,
            database: db,
            movementRepo: movementRepo,
            directoryRepo: directoryRepo,
            materialsRepo: materialsRepo,
            requireWeightPhoto: session.role != 'admin',
          ),
        );

    void openExport() => _push(
          MovementFormScreen(
            isImport: false,
            warehouseId: session.warehouseId,
            userId: session.userId,
            userName: session.fullName,
            database: db,
            movementRepo: movementRepo,
            directoryRepo: directoryRepo,
            materialsRepo: materialsRepo,
            requireWeightPhoto: session.role != 'admin',
          ),
        );

    void openCoils() => _push(
          CustomerCoilsScreen(
            db: db,
            syncEngine: syncEngine,
            warehouseId: session.warehouseId,
          ),
        );

    void openCalculator() => _push(const SteelCalculatorScreen());
    void openStatement() => _push(PartyStatementScreen(db: db));
    void openArchive() => _push(
          InternalArchiveScreen(
            db: db,
            dio: dio,
            currentUserId: session.userId,
            currentUserName: session.fullName,
            currentRole: session.role,
            currentWarehouseId: session.warehouseId,
          ),
        );

    Widget buildKeeperHome({required bool isAdmin}) => KeeperDashboardScreen(
          db: db,
          warehouseName: session.warehouseName,
          isAdmin: isAdmin,
          syncState: syncState,
          pendingCount: pendingCount,
          onSyncTap: openSyncQueue,
          onToggleTheme: _toggleTheme,
          onLogout: _logout,
          onOpenImport: openImport,
          onOpenExport: openExport,
          onOpenCoils: openCoils,
          onOpenTransfers: openTransfers,
          onOpenServices: () => _push(
            KeeperServicesScreen(
              onOpenReturns: () => openReturns(canRecord: true),
              onOpenInvoices: () => openInvoices(canViewPrices: isAdmin),
              onOpenRolling: openRolling,
              onOpenQr: openQr,
              onOpenStatement: openStatement,
              onOpenCalculator: openCalculator,
              onOpenArchive: openArchive,
            ),
          ),
          onOpenLedger: openLedger,
          onOpenInventory: openInventory,
          onOpenReturns: () => openReturns(canRecord: true),
          onRefresh: () => syncEngine.syncNow(force: true),
          onOpenAdmin: isAdmin ? () => Navigator.of(context).popUntil((r) => r.isFirst) : null,
          dio: dio,
          currentUserId: session.userId,
          currentRole: session.role,
        );

    if (session.role == 'modifier') {
      return ModifierScreen(
        db: db,
        syncEngine: syncEngine,
        syncState: syncState,
        pendingCount: pendingCount,
        onSyncTap: openSyncQueue,
        onToggleTheme: _toggleTheme,
        onLogout: _logout,
      );
    }

    if (session.role == 'accountant') {
      return AccountantScreen(
        db: db,
        dio: dio,
        syncEngine: syncEngine,
        syncState: syncState,
        pendingSyncCount: pendingCount,
        canUnverify: false,
        onOpenReturns: () => openReturns(canRecord: false),
        onToggleTheme: _toggleTheme,
        onLogout: _logout,
      );
    }

    if (session.role == 'manager') {
      return ManagerScreen(
        db: db,
        dio: dio,
        syncEngine: syncEngine,
        syncState: syncState,
        pendingSyncCount: pendingCount,
        warehouseId: session.warehouseId.isEmpty ? null : session.warehouseId,
        onOpenReturns: () => openReturns(canRecord: false),
        onOpenLedger: openLedger,
        onOpenArchive: openArchive,
        onToggleTheme: _toggleTheme,
        onLogout: _logout,
      );
    }

    if (session.role == 'admin') {
      return AdminScreen(
        db: db,
        dio: dio,
        syncState: syncState,
        pendingCount: pendingCount,
        onSyncTap: openSyncQueue,
        onToggleTheme: _toggleTheme,
        onLogout: _logout,
        onOpenKeeperHome: () => _push(buildKeeperHome(isAdmin: true)),
        onOpenManager: () => _push(
          ManagerScreen(
            db: db,
            dio: dio,
            syncEngine: syncEngine,
            syncState: syncState,
            pendingSyncCount: pendingCount,
            onOpenReturns: () => openReturns(canRecord: true),
            onOpenLedger: openLedger,
            onOpenArchive: openArchive,
            onToggleTheme: _toggleTheme,
            onLogout: _logout,
          ),
        ),
        onOpenAccountant: () => _push(
          AccountantScreen(
            db: db,
            dio: dio,
            syncEngine: syncEngine,
            syncState: syncState,
            pendingSyncCount: pendingCount,
            canUnverify: true,
            onOpenReturns: () => openReturns(canRecord: true),
            onToggleTheme: _toggleTheme,
            onLogout: _logout,
          ),
        ),
        onOpenInvoices: () => openInvoices(canViewPrices: true),
        onOpenRolling: openRolling,
        onOpenTransfers: openTransfers,
        onOpenReturns: () => openReturns(canRecord: true),
        onOpenQr: openQr,
        onOpenInventory: openInventory,
        onOpenArchive: openArchive,
      );
    }

    return buildKeeperHome(isAdmin: false);
  }
}
