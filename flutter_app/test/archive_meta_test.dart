import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/archive/archive_meta.dart';

void main() {
  test('ArchiveMeta encodes and decodes identically to Web archive-meta.ts', () {
    final encoded = ArchiveMeta.encodeNotes(
      category: 'فواتير',
      party: 'شركة الهدى | حلب',
      refCode: 'INV-2026-041',
      docDate: '2026-12-30',
      sizeKb: 142,
      notes: 'توقيع السائق',
    );
    expect(encoded, 'masto_archive|v=1|cat=فواتير|party=شركة الهدى حلب|ref=INV-2026-041|date=2026-12-30|kb=142||توقيع السائق');

    final decoded = ArchiveMeta.decodeNotes(encoded);
    expect(decoded.category, 'فواتير');
    expect(decoded.party, 'شركة الهدى حلب');
    expect(decoded.refCode, 'INV-2026-041');
    expect(decoded.docDate, '2026-12-30');
    expect(decoded.sizeKb, 142);
    expect(decoded.notes, 'توقيع السائق');
  });

  test('ArchiveMeta storage refs reject traversal paths and match multi-word filters', () {
    final path = ArchiveMeta.buildStoragePath(
      warehouseId: '12345678-aaaa-bbbb-cccc-1234567890ab',
      docDate: '2026-12-30',
      id: 'doc-1',
      ext: 'webp',
    );
    expect(path, 'archives/12345678-aaaa-bbbb-cccc-1234567890ab/2026-12/doc-1.webp');
    expect(ArchiveMeta.extractStoragePath(ArchiveMeta.toStorageRef(path)), path);
    expect(ArchiveMeta.extractStoragePath('storage:../secret.txt'), isNull);

    final notes = ArchiveMeta.encodeNotes(
      category: 'قبان ووزن',
      party: 'أبو خالد',
      refCode: 'WB-99',
      docDate: '2026-12-20',
      notes: 'رول 3 مم',
    );
    expect(
      ArchiveMeta.matchesFilter(
        name: 'وزن قبان سيارة 5512',
        rawNotes: notes,
        createdAt: '2026-12-20T09:00:00Z',
        createdByName: 'أحمد',
        warehouseId: 'wh-1',
        query: 'قبان wb-99 خالد',
        categoryFilter: 'قبان ووزن',
        fromDay: '2026-12-01',
        toDay: '2026-12-31',
        warehouseFilter: 'wh-1',
      ),
      isTrue,
    );
  });
}
