import 'package:flutter/material.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;

/// واجهة الإدارة المركزية الكاملة (مطابقة لـ `src/routes/_authenticated/admin.tsx`):
/// - نظرة عامة وانتقال سريع لجميع الشاشات
/// - إدارة المستودعات وتذييل الفواتير (`warehouses`)
/// - إدارة الموظفين (`staff`)
/// - إدارة طابعات IP (`warehouse_printers`)
class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    required this.db,
    required this.dio,
    required this.syncState,
    required this.pendingCount,
    required this.onSyncTap,
    required this.onToggleTheme,
    required this.onLogout,
    required this.onOpenKeeperHome,
    required this.onOpenManager,
    required this.onOpenAccountant,
    required this.onOpenInvoices,
    required this.onOpenRolling,
    required this.onOpenTransfers,
    required this.onOpenReturns,
    required this.onOpenQr,
    required this.onOpenInventory,
  });

  final AppDatabase db;
  final DioClient dio;
  final NetworkSyncState syncState;
  final int pendingCount;
  final VoidCallback onSyncTap;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final VoidCallback onOpenKeeperHome;
  final VoidCallback onOpenManager;
  final VoidCallback onOpenAccountant;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenRolling;
  final VoidCallback onOpenTransfers;
  final VoidCallback onOpenReturns;
  final VoidCallback onOpenQr;
  final VoidCallback onOpenInventory;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  String _tab = 'overview'; // overview | warehouses | staff | printers | bots | archives
  bool _loading = false;
  List<Map<String, dynamic>> _warehouses = [];
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _printers = [];
  List<Map<String, dynamic>> _bots = [];
  List<Map<String, dynamic>> _archives = [];

  Future<void> _loadTab(String tab) async {
    setState(() {
      _tab = tab;
      if (tab != 'overview') _loading = true;
    });
    if (tab == 'overview') return;
    try {
      if (tab == 'warehouses') {
        final res = await widget.dio.getTable('warehouses', query: {'order': 'name.asc'});
        _warehouses = List<Map<String, dynamic>>.from((res.data as List?) ?? []);
      } else if (tab == 'staff') {
        final whRes = await widget.dio.getTable('warehouses', select: 'id,name', query: {'order': 'name.asc'});
        _warehouses = List<Map<String, dynamic>>.from((whRes.data as List?) ?? []);
        final res = await widget.dio.getTable('staff', query: {'order': 'full_name.asc'});
        _staff = List<Map<String, dynamic>>.from((res.data as List?) ?? []);
      } else if (tab == 'printers') {
        final whRes = await widget.dio.getTable('warehouses', select: 'id,name', query: {'order': 'name.asc'});
        _warehouses = List<Map<String, dynamic>>.from((whRes.data as List?) ?? []);
        final res = await widget.dio.getTable('warehouse_printers', query: {'order': 'name.asc'});
        _printers = List<Map<String, dynamic>>.from((res.data as List?) ?? []);
      } else if (tab == 'bots') {
        final whRes = await widget.dio.getTable('warehouses', select: 'id,name', query: {'order': 'name.asc'});
        _warehouses = List<Map<String, dynamic>>.from((whRes.data as List?) ?? []);
        final res = await widget.dio.getTable('warehouse_bots', query: {'order': 'created_at.desc'});
        _bots = List<Map<String, dynamic>>.from((res.data as List?) ?? []);
      } else if (tab == 'archives') {
        final res = await widget.dio.getTable('daily_reports', query: {'order': 'report_day.desc', 'limit': 100});
        _archives = List<Map<String, dynamic>>.from((res.data as List?) ?? []);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تتطلب إدارة الإعدادات اتصالاً بالإنترنت'), backgroundColor: MastoColors.returnAmber),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editWarehouseDialog([Map<String, dynamic>? row]) async {
    final nameCtrl = TextEditingController(text: row?['name']?.toString() ?? '');
    final addrCtrl = TextEditingController(text: row?['invoice_address']?.toString() ?? '');
    final phonesCtrl = TextEditingController(text: row?['invoice_phones']?.toString() ?? '');
    final noteCtrl = TextEditingController(text: row?['invoice_footer_note']?.toString() ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(row == null ? 'إضافة مستودع جديد' : 'تعديل المستودع وتذييل الفاتورة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المستودع *')),
              const SizedBox(height: 10),
              TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'عنوان تذييل الفاتورة')),
              const SizedBox(height: 10),
              TextField(controller: phonesCtrl, decoration: const InputDecoration(labelText: 'أرقام الهواتف (مفصولة بفاصلة أو |)')),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'ملاحظة التذييل / وسائل التواصل')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final body = {
        'name': nameCtrl.text.trim(),
        'invoice_address': addrCtrl.text.trim(),
        'invoice_phones': phonesCtrl.text.trim(),
        'invoice_footer_note': noteCtrl.text.trim(),
      };
      try {
        if (row == null) {
          await widget.dio.dio.post<dynamic>('/rest/v1/warehouses', data: body);
        } else {
          await widget.dio.dio.patch<dynamic>(
            '/rest/v1/warehouses',
            queryParameters: {'id': 'eq.${row['id']}'},
            data: body,
          );
        }
        await _loadTab('warehouses');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e'), backgroundColor: MastoColors.danger));
        }
      }
    }
    nameCtrl.dispose();
    addrCtrl.dispose();
    phonesCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _addStaffDialog() async {
    final nameCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final tokenCtrl = TextEditingController(text: 'MASTO-2024');
    String role = 'keeper';
    String? whId = _warehouses.isNotEmpty ? _warehouses.first['id']?.toString() : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('إضافة موظف جديد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل *')),
                const SizedBox(height: 10),
                TextField(controller: pinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رمز الدخول (PIN) *')),
                const SizedBox(height: 10),
                TextField(controller: tokenCtrl, decoration: const InputDecoration(labelText: 'رمز الأمان *')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'الدور *'),
                  items: const [
                    DropdownMenuItem(value: 'keeper', child: Text('أمين مستودع')),
                    DropdownMenuItem(value: 'accountant', child: Text('محاسب')),
                    DropdownMenuItem(value: 'manager', child: Text('مدير فرع')),
                    DropdownMenuItem(value: 'modifier', child: Text('معدّل / تصحيحات')),
                    DropdownMenuItem(value: 'admin', child: Text('إدارة مركزية')),
                  ],
                  onChanged: (v) => setDlg(() => role = v ?? 'keeper'),
                ),
                const SizedBox(height: 10),
                if (role != 'admin' && role != 'modifier' && _warehouses.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: whId,
                    decoration: const InputDecoration(labelText: 'المستودع المعيّن *'),
                    items: _warehouses
                        .map((w) => DropdownMenuItem(value: w['id'].toString(), child: Text(w['name']?.toString() ?? '')))
                        .toList(),
                    onChanged: (v) => setDlg(() => whId = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty && pinCtrl.text.trim().isNotEmpty) {
      try {
        await widget.dio.dio.post<dynamic>('/rest/v1/staff', data: {
          'full_name': nameCtrl.text.trim(),
          'pin_code': pinCtrl.text.trim(),
          'security_token': tokenCtrl.text.trim(),
          'role': role,
          'warehouse_id': (role == 'admin' || role == 'modifier') ? null : whId,
          'active': true,
        });
        await _loadTab('staff');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّرت الإضافة: $e'), backgroundColor: MastoColors.danger));
        }
      }
    }
    nameCtrl.dispose();
    pinCtrl.dispose();
    tokenCtrl.dispose();
  }

  Future<void> _addPrinterDialog() async {
    final nameCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    String? whId = _warehouses.isNotEmpty ? _warehouses.first['id']?.toString() : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('إضافة طابعة IP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الطابعة *')),
              const SizedBox(height: 10),
              TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'عنوان IP / رابط الطباعة *', hintText: '192.168.1.50:9100')),
              const SizedBox(height: 10),
              if (_warehouses.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: whId,
                  decoration: const InputDecoration(labelText: 'المستودع *'),
                  items: _warehouses
                      .map((w) => DropdownMenuItem(value: w['id'].toString(), child: Text(w['name']?.toString() ?? '')))
                      .toList(),
                  onChanged: (v) => setDlg(() => whId = v),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty && addrCtrl.text.trim().isNotEmpty && whId != null) {
      try {
        await widget.dio.dio.post<dynamic>('/rest/v1/warehouse_printers', data: {
          'name': nameCtrl.text.trim(),
          'address': addrCtrl.text.trim(),
          'warehouse_id': whId,
        });
        await _loadTab('printers');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e'), backgroundColor: MastoColors.danger));
        }
      }
    }
    nameCtrl.dispose();
    addrCtrl.dispose();
  }

  Future<void> _addBotDialog() async {
    final tokenCtrl = TextEditingController();
    final chatCtrl = TextEditingController();
    String? whId = _warehouses.isNotEmpty ? _warehouses.first['id']?.toString() : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('ربط بوت تلغرام لمستودع'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: tokenCtrl, decoration: const InputDecoration(labelText: 'Bot Token *')),
              const SizedBox(height: 10),
              TextField(controller: chatCtrl, decoration: const InputDecoration(labelText: 'Chat ID *')),
              const SizedBox(height: 10),
              if (_warehouses.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: whId,
                  decoration: const InputDecoration(labelText: 'المستودع *'),
                  items: _warehouses
                      .map((w) => DropdownMenuItem(value: w['id'].toString(), child: Text(w['name']?.toString() ?? '')))
                      .toList(),
                  onChanged: (v) => setDlg(() => whId = v),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );

    if (ok == true && tokenCtrl.text.trim().isNotEmpty && chatCtrl.text.trim().isNotEmpty && whId != null) {
      try {
        await widget.dio.dio.post<dynamic>('/rest/v1/warehouse_bots', data: {
          'warehouse_id': whId,
          'bot_token': tokenCtrl.text.trim(),
          'chat_id': chatCtrl.text.trim(),
        });
        await _loadTab('bots');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e'), backgroundColor: MastoColors.danger));
        }
      }
    }
    tokenCtrl.dispose();
    chatCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MastoAppShell(
      title: 'الإدارة المركزية',
      subtitle: 'مسطو ستيل — صلاحية الإدارة',
      syncState: widget.syncState,
      pendingCount: widget.pendingCount,
      onSyncTap: widget.onSyncTap,
      onToggleTheme: widget.onToggleTheme,
      onLogout: widget.onLogout,
      floatingActionButton: switch (_tab) {
        'warehouses' => FloatingActionButton.extended(
            onPressed: () => _editWarehouseDialog(),
            backgroundColor: MastoColors.primary,
            foregroundColor: const Color(0xFF14161A),
            icon: const Icon(Icons.add_rounded),
            label: const Text('مستودع'),
          ),
        'staff' => FloatingActionButton.extended(
            onPressed: _addStaffDialog,
            backgroundColor: MastoColors.primary,
            foregroundColor: const Color(0xFF14161A),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('موظف'),
          ),
        'printers' => FloatingActionButton.extended(
            onPressed: _addPrinterDialog,
            backgroundColor: MastoColors.primary,
            foregroundColor: const Color(0xFF14161A),
            icon: const Icon(Icons.print_rounded),
            label: const Text('طابعة IP'),
          ),
        'bots' => FloatingActionButton.extended(
            onPressed: _addBotDialog,
            backgroundColor: MastoColors.primary,
            foregroundColor: const Color(0xFF14161A),
            icon: const Icon(Icons.send_rounded),
            label: const Text('بوت تلغرام'),
          ),
        _ => null,
      },
      bottomNavItems: [
        MastoNavItem(label: 'الإدارة', icon: Icons.shield_outlined, activeIcon: Icons.shield_rounded, active: true, onTap: () => _loadTab('overview')),
        MastoNavItem(label: 'المستودع', icon: Icons.warehouse_outlined, onTap: widget.onOpenKeeperHome),
        MastoNavItem(label: 'الفواتير', icon: Icons.receipt_long_outlined, onTap: widget.onOpenInvoices),
        MastoNavItem(label: 'مرتجع', icon: Icons.undo_rounded, onTap: widget.onOpenReturns),
        MastoNavItem(label: 'المخزون', icon: Icons.inventory_2_outlined, onTap: widget.onOpenInventory),
      ],
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                for (final (k, l, ic) in [
                  ('overview', 'نظرة عامة', Icons.dashboard_outlined),
                  ('warehouses', 'المستودعات', Icons.warehouse_outlined),
                  ('staff', 'الموظفون', Icons.people_outline_rounded),
                  ('printers', 'الطابعات (IP)', Icons.print_outlined),
                  ('bots', 'بوتات تلغرام', Icons.send_outlined),
                  ('archives', 'الأرشيف اليومي', Icons.picture_as_pdf_outlined),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      avatar: Icon(ic, size: 15),
                      label: Text(l),
                      selected: _tab == k,
                      onSelected: (_) => _loadTab(k),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : switch (_tab) {
                    'warehouses' => _buildWarehouses(),
                    'staff' => _buildStaff(),
                    'printers' => _buildPrinters(),
                    'bots' => _buildBots(),
                    'archives' => _buildArchives(),
                    _ => _buildOverview(),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    final shortcuts = [
      ('لوحة المستودع', 'الواردات والصادرات اليومية', Icons.warehouse_outlined, widget.onOpenKeeperHome),
      ('واجهة المدير', 'التسعير والمخزون والمرتجعات', Icons.badge_outlined, widget.onOpenManager),
      ('واجهة المحاسب', 'التشييك وتقرير المركبات', Icons.fact_check_outlined, widget.onOpenAccountant),
      ('سجل الفواتير', 'عرض وطباعة الفواتير A4', Icons.receipt_long_outlined, widget.onOpenInvoices),
      ('الدرفلة (خاص بنا)', 'تحويل رولات الشركة وسجل الهالك', Icons.layers_outlined, widget.onOpenRolling),
      ('المناقلات', 'نقل بين المستودعات مع OTP', Icons.swap_horiz_rounded, widget.onOpenTransfers),
      ('المرتجعات', 'إدارة جميع حركات المرتجع', Icons.undo_rounded, widget.onOpenReturns),
      ('إدارة QR', 'مسح وبحث وطباعة البطاقات', Icons.qr_code_2_rounded, widget.onOpenQr),
      ('المخزون الكلي', 'أرصدة جميع المواد', Icons.inventory_2_outlined, widget.onOpenInventory),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        StreamBuilder<List<Warehouse>>(
          stream: widget.db.select(widget.db.warehouses).watch(),
          builder: (_, whSnap) => StreamBuilder<List<Movement>>(
            stream: widget.db.select(widget.db.movements).watch(),
            builder: (_, mSnap) => StreamBuilder<List<Invoice>>(
              stream: widget.db.select(widget.db.invoices).watch(),
              builder: (_, iSnap) => Row(
                children: [
                  Expanded(child: _StatMini(label: 'المستودعات', value: '${(whSnap.data ?? []).length}', color: MastoColors.primary)),
                  const SizedBox(width: 8),
                  Expanded(child: _StatMini(label: 'الحركات', value: '${(mSnap.data ?? []).length}', color: MastoColors.accent)),
                  const SizedBox(width: 8),
                  Expanded(child: _StatMini(label: 'الفواتير', value: '${(iSnap.data ?? []).length}', color: MastoColors.success)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.32,
          ),
          itemCount: shortcuts.length,
          itemBuilder: (_, i) {
            final (title, desc, icon, onTap) = shortcuts[i];
            return MastoPanel(
              onTap: onTap,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: MastoColors.primary, size: 26),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                      Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWarehouses() {
    if (_warehouses.isEmpty) {
      return Center(child: Text('لا توجد مستودعات محمّلة', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: _warehouses.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final w = _warehouses[i];
        return MastoPanel(
          onTap: () => _editWarehouseDialog(w),
          child: Row(
            children: [
              const Icon(Icons.warehouse_outlined, color: MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(w['invoice_address']?.toString() ?? 'بدون عنوان تذييل', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              const Icon(Icons.edit_outlined, size: 18),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStaff() {
    if (_staff.isEmpty) {
      return Center(child: Text('لا يوجد موظفون محمّلون', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: _staff.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = _staff[i];
        final active = s['active'] == true;
        return MastoPanel(
          child: Row(
            children: [
              Icon(Icons.person_outline_rounded, color: active ? MastoColors.primary : context.mastoMutedFg),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['full_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('الدور: ${s['role']} · PIN: ${s['pin_code']}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Switch(
                value: active,
                onChanged: (v) async {
                  await widget.dio.dio.patch<dynamic>(
                    '/rest/v1/staff',
                    queryParameters: {'id': 'eq.${s['id']}'},
                    data: {'active': v},
                  );
                  await _loadTab('staff');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPrinters() {
    if (_printers.isEmpty) {
      return Center(child: Text('لا توجد طابعات IP مضافة بعد', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: _printers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final p = _printers[i];
        return MastoPanel(
          child: Row(
            children: [
              const Icon(Icons.print_rounded, color: MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(p['address']?.toString() ?? '', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: MastoColors.danger, size: 20),
                onPressed: () async {
                  await widget.dio.dio.delete<dynamic>(
                    '/rest/v1/warehouse_printers',
                    queryParameters: {'id': 'eq.${p['id']}'},
                  );
                  await _loadTab('printers');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBots() {
    if (_bots.isEmpty) {
      return Center(child: Text('لا توجد بوتات تلغرام مخصصة بعد (يُستخدم البوت المشترك)', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: _bots.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final b = _bots[i];
        return MastoPanel(
          child: Row(
            children: [
              const Icon(Icons.send_rounded, color: MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Chat ID: ${b['chat_id'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('المستودع: ${b['warehouse_id'] ?? '—'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: MastoColors.danger, size: 20),
                onPressed: () async {
                  await widget.dio.dio.delete<dynamic>(
                    '/rest/v1/warehouse_bots',
                    queryParameters: {'id': 'eq.${b['id']}'},
                  );
                  await _loadTab('bots');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildArchives() {
    if (_archives.isEmpty) {
      return Center(child: Text('لا توجد تقارير يومية مؤرشفة بعد', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: _archives.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final a = _archives[i];
        return MastoPanel(
          child: Row(
            children: [
              const Icon(Icons.picture_as_pdf_outlined, color: MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تقرير يوم ${a['report_day'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('الحالة: ${a['status'] ?? 'sent'} · ${a['warehouse_id'] ?? ''}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MastoPanel(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
        ],
      ),
    );
  }
}
