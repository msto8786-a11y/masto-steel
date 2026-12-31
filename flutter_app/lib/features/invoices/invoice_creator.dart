import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/printing/ip_printer_service.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/numbering/code_generator.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';
import 'invoice_pdf_builder.dart';

/// إنشاء فاتورة مباشرة من حركات الصادر المحددة في سجل الحركات (Offline-First)
/// مع خيارات الطباعة الفورية / حفظ PDF / مشاركة / طباعة IP.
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
    String footerNote = '',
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
                'إنشاء مذكرة إخراج (${selectedExports.length} بنود · ${fmt.format(totalWeight)} كغ)',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
              ),
              const SizedBox(height: 12),
              TextField(controller: customerCtrl, decoration: const InputDecoration(labelText: 'السيد *')),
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
                  Navigator.pop(ctx, 'print_menu');
                },
                icon: const Icon(Icons.print_rounded),
                label: const Text('حفظ وخيارات الطباعة / حفظ PDF'),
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
      final existingNums = (await db.select(db.invoices).get()).map((i) => i.invoiceNumber);
      final localNum = CodeGenerator.nextCode(CodeGenerator.invoicePrefix, existingNums);
      final now = DateTime.now().toUtc();
      final customerName = customerCtrl.text.trim();
      final driverName = driverCtrl.text.trim();
      final vehicleNumber = vehicleCtrl.text.trim();
      final printerIp = printerIpCtrl.text.trim();

      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              id: invId,
              invoiceNumber: Value(localNum),
              customerName: customerName,
              driverName: Value(driverName),
              vehicleNumber: Value(vehicleNumber),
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
          'p_customer': customerName,
          'p_driver': driverName.isEmpty ? null : driverName,
          'p_vehicle': vehicleNumber.isEmpty ? null : vehicleNumber,
        },
      );

      if (mode == 'print_menu' && context.mounted) {
        await MastoPdfActions.showOptionsSheet(
          context: context,
          title: 'مذكرة إخراج $localNum — $customerName',
          fileName: 'dispatch_$localNum.pdf',
          buildBytes: () => MastoInvoicePdfBuilder.buildA4(
            invoiceNumber: localNum,
            createdAt: now,
            customerName: customerName,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            totalWeight: totalWeight,
            totalInArabicWords: 'فقط ${fmt.format(totalWeight)} كيلوغرام لا غير',
            items: selectedExports
                .map((m) => (
                      material: SteelCatalog.shortMaterialTitle(
                        m.material,
                        m.materialSpec,
                        stockClass: m.stockClass,
                        isRolled: (m.rollingJobId ?? '').isNotEmpty,
                      ),
                      spec: SteelCatalog.dimensionsOnlySpec(m.material, m.materialSpec, stockClass: m.stockClass),
                      weight: fmt.format(m.weight),
                    ))
                .toList(),
            footerAddress: footerAddress,
            footerPhones: footerPhones,
            footerNote: footerNote,
          ),
          onIpPrint: printerIp.isEmpty
              ? null
              : () async {
                  try {
                    await IpPrinterService().printInvoicePayload(
                      address: printerIp,
                      invoiceJson: {
                        'invoice_number': localNum,
                        'customer_name': customerName,
                        'driver_name': driverName,
                        'vehicle_number': vehicleNumber,
                        'total_weight': totalWeight,
                        'items': selectedExports
                            .map((m) => {'material': m.material, 'spec': m.materialSpec ?? '', 'weight': m.weight})
                            .toList(),
                      },
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم إرسال الفاتورة مباشرة للطابعة'), backgroundColor: MastoColors.success),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذّر الاتصال بالطابعة: $e'), backgroundColor: MastoColors.returnAmber),
                      );
                    }
                  }
                },
        );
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
