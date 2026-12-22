import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';
import '../../core/printing/ip_printer_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';
import 'invoice_pdf_builder.dart';

/// إنشاء فاتورة مباشرة من حركات الصادر المحددة في سجل الحركات (Offline-First)
/// مع طباعة فورية عبر IP الطابعة أو A4 PDF.
class LedgerInvoiceCreator {
  LedgerInvoiceCreator._();

  static const _uuid = Uuid();

  static Future<void> openDialog({
    required BuildContext context,
    required AppDatabase db,
    required SyncEngine syncEngine,
    required String warehouseId,
    required List<Movement> selectedExports,
    String footerAddress = 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
    List<String> footerPhones = const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'],
  }) async {
    if (selectedExports.isEmpty) return;

    final customerCtrl = TextEditingController(
      text: selectedExports.map((m) => m.partyName ?? '').firstWhere((s) => s.trim().isNotEmpty, orElse: () => ''),
    );
    final driverCtrl = TextEditingController(
      text: selectedExports.map((m) => m.driverName ?? '').firstWhere((s) => s.trim().isNotEmpty, orElse: () => ''),
    );
    final vehicleCtrl = TextEditingController(
      text: selectedExports.map((m) => m.vehicleNumber ?? '').firstWhere((s) => s.trim().isNotEmpty, orElse: () => ''),
    );
    final printerIpCtrl = TextEditingController();
    final totalWeight = selectedExports.fold<double>(0, (s, m) => s + m.weight);
    final fmt = NumberFormat('#,##0.##');

    final mode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'إنشاء فاتورة (${selectedExports.length} بنود · ${fmt.format(totalWeight)} كغ)',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
              ),
              const SizedBox(height: 12),
              TextField(controller: customerCtrl, decoration: const InputDecoration(labelText: 'اسم العميل *')),
              const SizedBox(height: 10),
              TextField(controller: driverCtrl, decoration: const InputDecoration(labelText: 'اسم السائق')),
              const SizedBox(height: 10),
              TextField(controller: vehicleCtrl, decoration: const InputDecoration(labelText: 'رقم المركبة')),
              const SizedBox(height: 10),
              TextField(
                controller: printerIpCtrl,
                decoration: const InputDecoration(
                  labelText: 'عنوان IP الطابعة للطباعة المباشرة (اختياري)',
                  hintText: '192.168.1.50:9100 أو http://192.168.1.50:8080/print',
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () {
                  if (customerCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx, printerIpCtrl.text.trim().isNotEmpty ? 'ip' : 'pdf');
                },
                icon: const Icon(Icons.print_rounded),
                label: const Text('حفظ وطباعة الفاتورة فوراً'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  if (customerCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx, 'save');
                },
                child: const Text('حفظ فقط بدون طباعة'),
              ),
            ],
          ),
        ),
      ),
    );

    if (mode != null) {
      final invId = _uuid.v4();
      final localNum = 'L-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      final now = DateTime.now().toUtc();

      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              id: invId,
              invoiceNumber: Value(localNum),
              customerName: customerCtrl.text.trim(),
              driverName: Value(driverCtrl.text.trim()),
              vehicleNumber: Value(vehicleCtrl.text.trim()),
              total: Value(totalWeight),
              warehouseId: Value(warehouseId),
              syncStatus: const Value('pending'),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      for (final m in selectedExports) {
        await db.into(db.invoiceItems).insert(
              InvoiceItemsCompanion.insert(
                id: _uuid.v4(),
                invoiceId: invId,
                material: m.material,
                materialSpec: Value(m.materialSpec),
                weight: Value(m.weight),
                quantity: Value(m.itemCount > 0 ? m.itemCount.toDouble() : null),
              ),
            );
        await (db.update(db.movements)..where((t) => t.id.equals(m.id))).write(
          MovementsCompanion(invoiceNumber: Value(localNum), updatedAt: Value(now)),
        );
      }

      await syncEngine.enqueue(
        id: invId,
        entityType: 'invoice_from_exports',
        operation: 'rpc',
        rpcName: 'invoice_from_exports',
        payload: {
          'p_ids': selectedExports.map((m) => m.id).toList(),
          'p_customer': customerCtrl.text.trim(),
          'p_driver': driverCtrl.text.trim().isEmpty ? null : driverCtrl.text.trim(),
          'p_vehicle': vehicleCtrl.text.trim().isEmpty ? null : vehicleCtrl.text.trim(),
        },
      );

      final pdfBytes = await MastoInvoicePdfBuilder.buildA4(
        invoiceNumber: localNum,
        createdAt: now,
        customerName: customerCtrl.text.trim(),
        driverName: driverCtrl.text.trim(),
        vehicleNumber: vehicleCtrl.text.trim(),
        totalWeight: totalWeight,
        totalInArabicWords: 'فقط ${fmt.format(totalWeight)} كيلوغرام لا غير',
        items: selectedExports
            .map((m) => (
                  material: m.material,
                  spec: m.materialSpec ?? '',
                  weight: fmt.format(m.weight),
                ))
            .toList(),
        footerAddress: footerAddress,
        footerPhones: footerPhones,
      );

      if (mode == 'ip' && printerIpCtrl.text.trim().isNotEmpty) {
        try {
          await IpPrinterService().printInvoicePayload(
            address: printerIpCtrl.text.trim(),
            invoiceJson: {
              'invoice_number': localNum,
              'customer_name': customerCtrl.text.trim(),
              'driver_name': driverCtrl.text.trim(),
              'vehicle_number': vehicleCtrl.text.trim(),
              'total_weight': totalWeight,
              'items': selectedExports
                  .map((m) => {'material': m.material, 'spec': m.materialSpec ?? '', 'weight': m.weight})
                  .toList(),
            },
          );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم حفظ الفاتورة وإرسالها مباشرة للطابعة'), backgroundColor: MastoColors.success),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('حُفظت الفاتورة لكن تعذّر الاتصال بالطابعة: $e'), backgroundColor: MastoColors.returnAmber),
            );
          }
          await Printing.layoutPdf(onLayout: (_) async => pdfBytes);
        }
      } else if (mode == 'pdf') {
        await Printing.layoutPdf(onLayout: (_) async => pdfBytes);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ الفاتورة محلياً وإدراجها للمزامنة'), backgroundColor: MastoColors.success),
        );
      }
    }

    customerCtrl.dispose();
    driverCtrl.dispose();
    vehicleCtrl.dispose();
    printerIpCtrl.dispose();
  }
}
