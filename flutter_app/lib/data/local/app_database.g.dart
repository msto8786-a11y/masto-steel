// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $WarehousesTable extends Warehouses
    with TableInfo<$WarehousesTable, Warehouse> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WarehousesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _servicesJsonMeta =
      const VerificationMeta('servicesJson');
  @override
  late final GeneratedColumn<String> servicesJson = GeneratedColumn<String>(
      'services_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _invoiceAddressMeta =
      const VerificationMeta('invoiceAddress');
  @override
  late final GeneratedColumn<String> invoiceAddress = GeneratedColumn<String>(
      'invoice_address', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _invoicePhonesMeta =
      const VerificationMeta('invoicePhones');
  @override
  late final GeneratedColumn<String> invoicePhones = GeneratedColumn<String>(
      'invoice_phones', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _invoiceFooterNoteMeta =
      const VerificationMeta('invoiceFooterNote');
  @override
  late final GeneratedColumn<String> invoiceFooterNote =
      GeneratedColumn<String>('invoice_footer_note', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant(''));
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
      'active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("active" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        servicesJson,
        invoiceAddress,
        invoicePhones,
        invoiceFooterNote,
        active,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'warehouses';
  @override
  VerificationContext validateIntegrity(Insertable<Warehouse> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('services_json')) {
      context.handle(
          _servicesJsonMeta,
          servicesJson.isAcceptableOrUnknown(
              data['services_json']!, _servicesJsonMeta));
    }
    if (data.containsKey('invoice_address')) {
      context.handle(
          _invoiceAddressMeta,
          invoiceAddress.isAcceptableOrUnknown(
              data['invoice_address']!, _invoiceAddressMeta));
    }
    if (data.containsKey('invoice_phones')) {
      context.handle(
          _invoicePhonesMeta,
          invoicePhones.isAcceptableOrUnknown(
              data['invoice_phones']!, _invoicePhonesMeta));
    }
    if (data.containsKey('invoice_footer_note')) {
      context.handle(
          _invoiceFooterNoteMeta,
          invoiceFooterNote.isAcceptableOrUnknown(
              data['invoice_footer_note']!, _invoiceFooterNoteMeta));
    }
    if (data.containsKey('active')) {
      context.handle(_activeMeta,
          active.isAcceptableOrUnknown(data['active']!, _activeMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Warehouse map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Warehouse(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      servicesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}services_json'])!,
      invoiceAddress: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}invoice_address'])!,
      invoicePhones: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}invoice_phones'])!,
      invoiceFooterNote: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}invoice_footer_note'])!,
      active: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}active'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $WarehousesTable createAlias(String alias) {
    return $WarehousesTable(attachedDatabase, alias);
  }
}

class Warehouse extends DataClass implements Insertable<Warehouse> {
  final String id;
  final String name;
  final String servicesJson;
  final String invoiceAddress;
  final String invoicePhones;
  final String invoiceFooterNote;
  final bool active;
  final DateTime updatedAt;
  const Warehouse(
      {required this.id,
      required this.name,
      required this.servicesJson,
      required this.invoiceAddress,
      required this.invoicePhones,
      required this.invoiceFooterNote,
      required this.active,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['services_json'] = Variable<String>(servicesJson);
    map['invoice_address'] = Variable<String>(invoiceAddress);
    map['invoice_phones'] = Variable<String>(invoicePhones);
    map['invoice_footer_note'] = Variable<String>(invoiceFooterNote);
    map['active'] = Variable<bool>(active);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  WarehousesCompanion toCompanion(bool nullToAbsent) {
    return WarehousesCompanion(
      id: Value(id),
      name: Value(name),
      servicesJson: Value(servicesJson),
      invoiceAddress: Value(invoiceAddress),
      invoicePhones: Value(invoicePhones),
      invoiceFooterNote: Value(invoiceFooterNote),
      active: Value(active),
      updatedAt: Value(updatedAt),
    );
  }

  factory Warehouse.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Warehouse(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      servicesJson: serializer.fromJson<String>(json['servicesJson']),
      invoiceAddress: serializer.fromJson<String>(json['invoiceAddress']),
      invoicePhones: serializer.fromJson<String>(json['invoicePhones']),
      invoiceFooterNote: serializer.fromJson<String>(json['invoiceFooterNote']),
      active: serializer.fromJson<bool>(json['active']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'servicesJson': serializer.toJson<String>(servicesJson),
      'invoiceAddress': serializer.toJson<String>(invoiceAddress),
      'invoicePhones': serializer.toJson<String>(invoicePhones),
      'invoiceFooterNote': serializer.toJson<String>(invoiceFooterNote),
      'active': serializer.toJson<bool>(active),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Warehouse copyWith(
          {String? id,
          String? name,
          String? servicesJson,
          String? invoiceAddress,
          String? invoicePhones,
          String? invoiceFooterNote,
          bool? active,
          DateTime? updatedAt}) =>
      Warehouse(
        id: id ?? this.id,
        name: name ?? this.name,
        servicesJson: servicesJson ?? this.servicesJson,
        invoiceAddress: invoiceAddress ?? this.invoiceAddress,
        invoicePhones: invoicePhones ?? this.invoicePhones,
        invoiceFooterNote: invoiceFooterNote ?? this.invoiceFooterNote,
        active: active ?? this.active,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Warehouse copyWithCompanion(WarehousesCompanion data) {
    return Warehouse(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      servicesJson: data.servicesJson.present
          ? data.servicesJson.value
          : this.servicesJson,
      invoiceAddress: data.invoiceAddress.present
          ? data.invoiceAddress.value
          : this.invoiceAddress,
      invoicePhones: data.invoicePhones.present
          ? data.invoicePhones.value
          : this.invoicePhones,
      invoiceFooterNote: data.invoiceFooterNote.present
          ? data.invoiceFooterNote.value
          : this.invoiceFooterNote,
      active: data.active.present ? data.active.value : this.active,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Warehouse(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('servicesJson: $servicesJson, ')
          ..write('invoiceAddress: $invoiceAddress, ')
          ..write('invoicePhones: $invoicePhones, ')
          ..write('invoiceFooterNote: $invoiceFooterNote, ')
          ..write('active: $active, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, servicesJson, invoiceAddress,
      invoicePhones, invoiceFooterNote, active, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Warehouse &&
          other.id == this.id &&
          other.name == this.name &&
          other.servicesJson == this.servicesJson &&
          other.invoiceAddress == this.invoiceAddress &&
          other.invoicePhones == this.invoicePhones &&
          other.invoiceFooterNote == this.invoiceFooterNote &&
          other.active == this.active &&
          other.updatedAt == this.updatedAt);
}

class WarehousesCompanion extends UpdateCompanion<Warehouse> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> servicesJson;
  final Value<String> invoiceAddress;
  final Value<String> invoicePhones;
  final Value<String> invoiceFooterNote;
  final Value<bool> active;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const WarehousesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.servicesJson = const Value.absent(),
    this.invoiceAddress = const Value.absent(),
    this.invoicePhones = const Value.absent(),
    this.invoiceFooterNote = const Value.absent(),
    this.active = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WarehousesCompanion.insert({
    required String id,
    required String name,
    this.servicesJson = const Value.absent(),
    this.invoiceAddress = const Value.absent(),
    this.invoicePhones = const Value.absent(),
    this.invoiceFooterNote = const Value.absent(),
    this.active = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name);
  static Insertable<Warehouse> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? servicesJson,
    Expression<String>? invoiceAddress,
    Expression<String>? invoicePhones,
    Expression<String>? invoiceFooterNote,
    Expression<bool>? active,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (servicesJson != null) 'services_json': servicesJson,
      if (invoiceAddress != null) 'invoice_address': invoiceAddress,
      if (invoicePhones != null) 'invoice_phones': invoicePhones,
      if (invoiceFooterNote != null) 'invoice_footer_note': invoiceFooterNote,
      if (active != null) 'active': active,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WarehousesCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? servicesJson,
      Value<String>? invoiceAddress,
      Value<String>? invoicePhones,
      Value<String>? invoiceFooterNote,
      Value<bool>? active,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return WarehousesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      servicesJson: servicesJson ?? this.servicesJson,
      invoiceAddress: invoiceAddress ?? this.invoiceAddress,
      invoicePhones: invoicePhones ?? this.invoicePhones,
      invoiceFooterNote: invoiceFooterNote ?? this.invoiceFooterNote,
      active: active ?? this.active,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (servicesJson.present) {
      map['services_json'] = Variable<String>(servicesJson.value);
    }
    if (invoiceAddress.present) {
      map['invoice_address'] = Variable<String>(invoiceAddress.value);
    }
    if (invoicePhones.present) {
      map['invoice_phones'] = Variable<String>(invoicePhones.value);
    }
    if (invoiceFooterNote.present) {
      map['invoice_footer_note'] = Variable<String>(invoiceFooterNote.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WarehousesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('servicesJson: $servicesJson, ')
          ..write('invoiceAddress: $invoiceAddress, ')
          ..write('invoicePhones: $invoicePhones, ')
          ..write('invoiceFooterNote: $invoiceFooterNote, ')
          ..write('active: $active, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MaterialsTable extends Materials
    with TableInfo<$MaterialsTable, Material> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MaterialsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [id, name, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'materials';
  @override
  VerificationContext validateIntegrity(Insertable<Material> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Material map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Material(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $MaterialsTable createAlias(String alias) {
    return $MaterialsTable(attachedDatabase, alias);
  }
}

class Material extends DataClass implements Insertable<Material> {
  final String id;
  final String name;
  final DateTime updatedAt;
  const Material(
      {required this.id, required this.name, required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MaterialsCompanion toCompanion(bool nullToAbsent) {
    return MaterialsCompanion(
      id: Value(id),
      name: Value(name),
      updatedAt: Value(updatedAt),
    );
  }

  factory Material.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Material(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Material copyWith({String? id, String? name, DateTime? updatedAt}) =>
      Material(
        id: id ?? this.id,
        name: name ?? this.name,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Material copyWithCompanion(MaterialsCompanion data) {
    return Material(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Material(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Material &&
          other.id == this.id &&
          other.name == this.name &&
          other.updatedAt == this.updatedAt);
}

class MaterialsCompanion extends UpdateCompanion<Material> {
  final Value<String> id;
  final Value<String> name;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MaterialsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MaterialsCompanion.insert({
    required String id,
    required String name,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name);
  static Insertable<Material> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MaterialsCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return MaterialsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MaterialsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MaterialSpecsTable extends MaterialSpecs
    with TableInfo<$MaterialSpecsTable, MaterialSpec> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MaterialSpecsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _materialIdMeta =
      const VerificationMeta('materialId');
  @override
  late final GeneratedColumn<String> materialId = GeneratedColumn<String>(
      'material_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [id, materialId, name, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'material_specs';
  @override
  VerificationContext validateIntegrity(Insertable<MaterialSpec> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('material_id')) {
      context.handle(
          _materialIdMeta,
          materialId.isAcceptableOrUnknown(
              data['material_id']!, _materialIdMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MaterialSpec map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MaterialSpec(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      materialId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material_id']),
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $MaterialSpecsTable createAlias(String alias) {
    return $MaterialSpecsTable(attachedDatabase, alias);
  }
}

class MaterialSpec extends DataClass implements Insertable<MaterialSpec> {
  final String id;
  final String? materialId;
  final String name;
  final DateTime updatedAt;
  const MaterialSpec(
      {required this.id,
      this.materialId,
      required this.name,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || materialId != null) {
      map['material_id'] = Variable<String>(materialId);
    }
    map['name'] = Variable<String>(name);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MaterialSpecsCompanion toCompanion(bool nullToAbsent) {
    return MaterialSpecsCompanion(
      id: Value(id),
      materialId: materialId == null && nullToAbsent
          ? const Value.absent()
          : Value(materialId),
      name: Value(name),
      updatedAt: Value(updatedAt),
    );
  }

  factory MaterialSpec.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MaterialSpec(
      id: serializer.fromJson<String>(json['id']),
      materialId: serializer.fromJson<String?>(json['materialId']),
      name: serializer.fromJson<String>(json['name']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'materialId': serializer.toJson<String?>(materialId),
      'name': serializer.toJson<String>(name),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  MaterialSpec copyWith(
          {String? id,
          Value<String?> materialId = const Value.absent(),
          String? name,
          DateTime? updatedAt}) =>
      MaterialSpec(
        id: id ?? this.id,
        materialId: materialId.present ? materialId.value : this.materialId,
        name: name ?? this.name,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  MaterialSpec copyWithCompanion(MaterialSpecsCompanion data) {
    return MaterialSpec(
      id: data.id.present ? data.id.value : this.id,
      materialId:
          data.materialId.present ? data.materialId.value : this.materialId,
      name: data.name.present ? data.name.value : this.name,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MaterialSpec(')
          ..write('id: $id, ')
          ..write('materialId: $materialId, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, materialId, name, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MaterialSpec &&
          other.id == this.id &&
          other.materialId == this.materialId &&
          other.name == this.name &&
          other.updatedAt == this.updatedAt);
}

class MaterialSpecsCompanion extends UpdateCompanion<MaterialSpec> {
  final Value<String> id;
  final Value<String?> materialId;
  final Value<String> name;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MaterialSpecsCompanion({
    this.id = const Value.absent(),
    this.materialId = const Value.absent(),
    this.name = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MaterialSpecsCompanion.insert({
    required String id,
    this.materialId = const Value.absent(),
    required String name,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name);
  static Insertable<MaterialSpec> custom({
    Expression<String>? id,
    Expression<String>? materialId,
    Expression<String>? name,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (materialId != null) 'material_id': materialId,
      if (name != null) 'name': name,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MaterialSpecsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? materialId,
      Value<String>? name,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return MaterialSpecsCompanion(
      id: id ?? this.id,
      materialId: materialId ?? this.materialId,
      name: name ?? this.name,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (materialId.present) {
      map['material_id'] = Variable<String>(materialId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MaterialSpecsCompanion(')
          ..write('id: $id, ')
          ..write('materialId: $materialId, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DirectoryEntriesTable extends DirectoryEntries
    with TableInfo<$DirectoryEntriesTable, DirectoryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DirectoryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
      'phone', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns =>
      [id, kind, name, phone, notes, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'directory_entries';
  @override
  VerificationContext validateIntegrity(Insertable<DirectoryEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
          _phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DirectoryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DirectoryEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      phone: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $DirectoryEntriesTable createAlias(String alias) {
    return $DirectoryEntriesTable(attachedDatabase, alias);
  }
}

class DirectoryEntry extends DataClass implements Insertable<DirectoryEntry> {
  final String id;
  final String kind;
  final String name;
  final String phone;
  final String notes;
  final DateTime updatedAt;
  const DirectoryEntry(
      {required this.id,
      required this.kind,
      required this.name,
      required this.phone,
      required this.notes,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['name'] = Variable<String>(name);
    map['phone'] = Variable<String>(phone);
    map['notes'] = Variable<String>(notes);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DirectoryEntriesCompanion toCompanion(bool nullToAbsent) {
    return DirectoryEntriesCompanion(
      id: Value(id),
      kind: Value(kind),
      name: Value(name),
      phone: Value(phone),
      notes: Value(notes),
      updatedAt: Value(updatedAt),
    );
  }

  factory DirectoryEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DirectoryEntry(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String>(json['phone']),
      notes: serializer.fromJson<String>(json['notes']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String>(phone),
      'notes': serializer.toJson<String>(notes),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DirectoryEntry copyWith(
          {String? id,
          String? kind,
          String? name,
          String? phone,
          String? notes,
          DateTime? updatedAt}) =>
      DirectoryEntry(
        id: id ?? this.id,
        kind: kind ?? this.kind,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        notes: notes ?? this.notes,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  DirectoryEntry copyWithCompanion(DirectoryEntriesCompanion data) {
    return DirectoryEntry(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      notes: data.notes.present ? data.notes.value : this.notes,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DirectoryEntry(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('notes: $notes, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, name, phone, notes, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DirectoryEntry &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.notes == this.notes &&
          other.updatedAt == this.updatedAt);
}

class DirectoryEntriesCompanion extends UpdateCompanion<DirectoryEntry> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> name;
  final Value<String> phone;
  final Value<String> notes;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DirectoryEntriesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.notes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DirectoryEntriesCompanion.insert({
    required String id,
    required String kind,
    required String name,
    this.phone = const Value.absent(),
    this.notes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        kind = Value(kind),
        name = Value(name);
  static Insertable<DirectoryEntry> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? notes,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (notes != null) 'notes': notes,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DirectoryEntriesCompanion copyWith(
      {Value<String>? id,
      Value<String>? kind,
      Value<String>? name,
      Value<String>? phone,
      Value<String>? notes,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return DirectoryEntriesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DirectoryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('notes: $notes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MovementsTable extends Movements
    with TableInfo<$MovementsTable, Movement> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MovementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _qrCodeMeta = const VerificationMeta('qrCode');
  @override
  late final GeneratedColumn<String> qrCode = GeneratedColumn<String>(
      'qr_code', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _ownershipMeta =
      const VerificationMeta('ownership');
  @override
  late final GeneratedColumn<String> ownership = GeneratedColumn<String>(
      'ownership', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('owned'));
  static const VerificationMeta _stockClassMeta =
      const VerificationMeta('stockClass');
  @override
  late final GeneratedColumn<String> stockClass = GeneratedColumn<String>(
      'stock_class', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('standard'));
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<double> weight = GeneratedColumn<double>(
      'weight', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _itemCountMeta =
      const VerificationMeta('itemCount');
  @override
  late final GeneratedColumn<int> itemCount = GeneratedColumn<int>(
      'item_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _materialMeta =
      const VerificationMeta('material');
  @override
  late final GeneratedColumn<String> material = GeneratedColumn<String>(
      'material', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _materialSpecMeta =
      const VerificationMeta('materialSpec');
  @override
  late final GeneratedColumn<String> materialSpec = GeneratedColumn<String>(
      'material_spec', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _partyNameMeta =
      const VerificationMeta('partyName');
  @override
  late final GeneratedColumn<String> partyName = GeneratedColumn<String>(
      'party_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _driverNameMeta =
      const VerificationMeta('driverName');
  @override
  late final GeneratedColumn<String> driverName = GeneratedColumn<String>(
      'driver_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _vehicleNumberMeta =
      const VerificationMeta('vehicleNumber');
  @override
  late final GeneratedColumn<String> vehicleNumber = GeneratedColumn<String>(
      'vehicle_number', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _warehouseIdMeta =
      const VerificationMeta('warehouseId');
  @override
  late final GeneratedColumn<String> warehouseId = GeneratedColumn<String>(
      'warehouse_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _returnOfMeta =
      const VerificationMeta('returnOf');
  @override
  late final GeneratedColumn<String> returnOf = GeneratedColumn<String>(
      'return_of', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _returnReasonMeta =
      const VerificationMeta('returnReason');
  @override
  late final GeneratedColumn<String> returnReason = GeneratedColumn<String>(
      'return_reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _transferIdMeta =
      const VerificationMeta('transferId');
  @override
  late final GeneratedColumn<String> transferId = GeneratedColumn<String>(
      'transfer_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _invoiceNumberMeta =
      const VerificationMeta('invoiceNumber');
  @override
  late final GeneratedColumn<String> invoiceNumber = GeneratedColumn<String>(
      'invoice_number', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _rollingJobIdMeta =
      const VerificationMeta('rollingJobId');
  @override
  late final GeneratedColumn<String> rollingJobId = GeneratedColumn<String>(
      'rolling_job_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sourceMovementIdMeta =
      const VerificationMeta('sourceMovementId');
  @override
  late final GeneratedColumn<String> sourceMovementId = GeneratedColumn<String>(
      'source_movement_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdByMeta =
      const VerificationMeta('createdBy');
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
      'created_by', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdByNameMeta =
      const VerificationMeta('createdByName');
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
      'created_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _imageUrlMeta =
      const VerificationMeta('imageUrl');
  @override
  late final GeneratedColumn<String> imageUrl = GeneratedColumn<String>(
      'image_url', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _localImagePathMeta =
      const VerificationMeta('localImagePath');
  @override
  late final GeneratedColumn<String> localImagePath = GeneratedColumn<String>(
      'local_image_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _verifiedMeta =
      const VerificationMeta('verified');
  @override
  late final GeneratedColumn<bool> verified = GeneratedColumn<bool>(
      'verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("verified" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _verifiedAtMeta =
      const VerificationMeta('verifiedAt');
  @override
  late final GeneratedColumn<DateTime> verifiedAt = GeneratedColumn<DateTime>(
      'verified_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _verifiedByNameMeta =
      const VerificationMeta('verifiedByName');
  @override
  late final GeneratedColumn<String> verifiedByName = GeneratedColumn<String>(
      'verified_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        qrCode,
        kind,
        ownership,
        stockClass,
        weight,
        itemCount,
        material,
        materialSpec,
        partyName,
        driverName,
        vehicleNumber,
        notes,
        warehouseId,
        returnOf,
        returnReason,
        transferId,
        invoiceNumber,
        rollingJobId,
        sourceMovementId,
        createdBy,
        createdByName,
        imageUrl,
        localImagePath,
        verified,
        verifiedAt,
        verifiedByName,
        syncStatus,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'movements';
  @override
  VerificationContext validateIntegrity(Insertable<Movement> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('qr_code')) {
      context.handle(_qrCodeMeta,
          qrCode.isAcceptableOrUnknown(data['qr_code']!, _qrCodeMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('ownership')) {
      context.handle(_ownershipMeta,
          ownership.isAcceptableOrUnknown(data['ownership']!, _ownershipMeta));
    }
    if (data.containsKey('stock_class')) {
      context.handle(
          _stockClassMeta,
          stockClass.isAcceptableOrUnknown(
              data['stock_class']!, _stockClassMeta));
    }
    if (data.containsKey('weight')) {
      context.handle(_weightMeta,
          weight.isAcceptableOrUnknown(data['weight']!, _weightMeta));
    } else if (isInserting) {
      context.missing(_weightMeta);
    }
    if (data.containsKey('item_count')) {
      context.handle(_itemCountMeta,
          itemCount.isAcceptableOrUnknown(data['item_count']!, _itemCountMeta));
    }
    if (data.containsKey('material')) {
      context.handle(_materialMeta,
          material.isAcceptableOrUnknown(data['material']!, _materialMeta));
    } else if (isInserting) {
      context.missing(_materialMeta);
    }
    if (data.containsKey('material_spec')) {
      context.handle(
          _materialSpecMeta,
          materialSpec.isAcceptableOrUnknown(
              data['material_spec']!, _materialSpecMeta));
    }
    if (data.containsKey('party_name')) {
      context.handle(_partyNameMeta,
          partyName.isAcceptableOrUnknown(data['party_name']!, _partyNameMeta));
    }
    if (data.containsKey('driver_name')) {
      context.handle(
          _driverNameMeta,
          driverName.isAcceptableOrUnknown(
              data['driver_name']!, _driverNameMeta));
    }
    if (data.containsKey('vehicle_number')) {
      context.handle(
          _vehicleNumberMeta,
          vehicleNumber.isAcceptableOrUnknown(
              data['vehicle_number']!, _vehicleNumberMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('warehouse_id')) {
      context.handle(
          _warehouseIdMeta,
          warehouseId.isAcceptableOrUnknown(
              data['warehouse_id']!, _warehouseIdMeta));
    }
    if (data.containsKey('return_of')) {
      context.handle(_returnOfMeta,
          returnOf.isAcceptableOrUnknown(data['return_of']!, _returnOfMeta));
    }
    if (data.containsKey('return_reason')) {
      context.handle(
          _returnReasonMeta,
          returnReason.isAcceptableOrUnknown(
              data['return_reason']!, _returnReasonMeta));
    }
    if (data.containsKey('transfer_id')) {
      context.handle(
          _transferIdMeta,
          transferId.isAcceptableOrUnknown(
              data['transfer_id']!, _transferIdMeta));
    }
    if (data.containsKey('invoice_number')) {
      context.handle(
          _invoiceNumberMeta,
          invoiceNumber.isAcceptableOrUnknown(
              data['invoice_number']!, _invoiceNumberMeta));
    }
    if (data.containsKey('rolling_job_id')) {
      context.handle(
          _rollingJobIdMeta,
          rollingJobId.isAcceptableOrUnknown(
              data['rolling_job_id']!, _rollingJobIdMeta));
    }
    if (data.containsKey('source_movement_id')) {
      context.handle(
          _sourceMovementIdMeta,
          sourceMovementId.isAcceptableOrUnknown(
              data['source_movement_id']!, _sourceMovementIdMeta));
    }
    if (data.containsKey('created_by')) {
      context.handle(_createdByMeta,
          createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta));
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
          _createdByNameMeta,
          createdByName.isAcceptableOrUnknown(
              data['created_by_name']!, _createdByNameMeta));
    }
    if (data.containsKey('image_url')) {
      context.handle(_imageUrlMeta,
          imageUrl.isAcceptableOrUnknown(data['image_url']!, _imageUrlMeta));
    }
    if (data.containsKey('local_image_path')) {
      context.handle(
          _localImagePathMeta,
          localImagePath.isAcceptableOrUnknown(
              data['local_image_path']!, _localImagePathMeta));
    }
    if (data.containsKey('verified')) {
      context.handle(_verifiedMeta,
          verified.isAcceptableOrUnknown(data['verified']!, _verifiedMeta));
    }
    if (data.containsKey('verified_at')) {
      context.handle(
          _verifiedAtMeta,
          verifiedAt.isAcceptableOrUnknown(
              data['verified_at']!, _verifiedAtMeta));
    }
    if (data.containsKey('verified_by_name')) {
      context.handle(
          _verifiedByNameMeta,
          verifiedByName.isAcceptableOrUnknown(
              data['verified_by_name']!, _verifiedByNameMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Movement map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Movement(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      qrCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}qr_code']),
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      ownership: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ownership'])!,
      stockClass: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stock_class'])!,
      weight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}weight'])!,
      itemCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}item_count'])!,
      material: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material'])!,
      materialSpec: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material_spec']),
      partyName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}party_name']),
      driverName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}driver_name']),
      vehicleNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_number']),
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      warehouseId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warehouse_id']),
      returnOf: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}return_of']),
      returnReason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}return_reason']),
      transferId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}transfer_id']),
      invoiceNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}invoice_number']),
      rollingJobId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}rolling_job_id']),
      sourceMovementId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}source_movement_id']),
      createdBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_by']),
      createdByName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_by_name']),
      imageUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}image_url']),
      localImagePath: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}local_image_path']),
      verified: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}verified'])!,
      verifiedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}verified_at']),
      verifiedByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}verified_by_name']),
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $MovementsTable createAlias(String alias) {
    return $MovementsTable(attachedDatabase, alias);
  }
}

class Movement extends DataClass implements Insertable<Movement> {
  final String id;
  final String? qrCode;
  final String kind;
  final String ownership;
  final String stockClass;
  final double weight;
  final int itemCount;
  final String material;
  final String? materialSpec;
  final String? partyName;
  final String? driverName;
  final String? vehicleNumber;
  final String? notes;
  final String? warehouseId;
  final String? returnOf;
  final String? returnReason;
  final String? transferId;
  final String? invoiceNumber;
  final String? rollingJobId;
  final String? sourceMovementId;
  final String? createdBy;
  final String? createdByName;
  final String? imageUrl;
  final String? localImagePath;
  final bool verified;
  final DateTime? verifiedAt;
  final String? verifiedByName;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Movement(
      {required this.id,
      this.qrCode,
      required this.kind,
      required this.ownership,
      required this.stockClass,
      required this.weight,
      required this.itemCount,
      required this.material,
      this.materialSpec,
      this.partyName,
      this.driverName,
      this.vehicleNumber,
      this.notes,
      this.warehouseId,
      this.returnOf,
      this.returnReason,
      this.transferId,
      this.invoiceNumber,
      this.rollingJobId,
      this.sourceMovementId,
      this.createdBy,
      this.createdByName,
      this.imageUrl,
      this.localImagePath,
      required this.verified,
      this.verifiedAt,
      this.verifiedByName,
      required this.syncStatus,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || qrCode != null) {
      map['qr_code'] = Variable<String>(qrCode);
    }
    map['kind'] = Variable<String>(kind);
    map['ownership'] = Variable<String>(ownership);
    map['stock_class'] = Variable<String>(stockClass);
    map['weight'] = Variable<double>(weight);
    map['item_count'] = Variable<int>(itemCount);
    map['material'] = Variable<String>(material);
    if (!nullToAbsent || materialSpec != null) {
      map['material_spec'] = Variable<String>(materialSpec);
    }
    if (!nullToAbsent || partyName != null) {
      map['party_name'] = Variable<String>(partyName);
    }
    if (!nullToAbsent || driverName != null) {
      map['driver_name'] = Variable<String>(driverName);
    }
    if (!nullToAbsent || vehicleNumber != null) {
      map['vehicle_number'] = Variable<String>(vehicleNumber);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || warehouseId != null) {
      map['warehouse_id'] = Variable<String>(warehouseId);
    }
    if (!nullToAbsent || returnOf != null) {
      map['return_of'] = Variable<String>(returnOf);
    }
    if (!nullToAbsent || returnReason != null) {
      map['return_reason'] = Variable<String>(returnReason);
    }
    if (!nullToAbsent || transferId != null) {
      map['transfer_id'] = Variable<String>(transferId);
    }
    if (!nullToAbsent || invoiceNumber != null) {
      map['invoice_number'] = Variable<String>(invoiceNumber);
    }
    if (!nullToAbsent || rollingJobId != null) {
      map['rolling_job_id'] = Variable<String>(rollingJobId);
    }
    if (!nullToAbsent || sourceMovementId != null) {
      map['source_movement_id'] = Variable<String>(sourceMovementId);
    }
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    if (!nullToAbsent || createdByName != null) {
      map['created_by_name'] = Variable<String>(createdByName);
    }
    if (!nullToAbsent || imageUrl != null) {
      map['image_url'] = Variable<String>(imageUrl);
    }
    if (!nullToAbsent || localImagePath != null) {
      map['local_image_path'] = Variable<String>(localImagePath);
    }
    map['verified'] = Variable<bool>(verified);
    if (!nullToAbsent || verifiedAt != null) {
      map['verified_at'] = Variable<DateTime>(verifiedAt);
    }
    if (!nullToAbsent || verifiedByName != null) {
      map['verified_by_name'] = Variable<String>(verifiedByName);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MovementsCompanion toCompanion(bool nullToAbsent) {
    return MovementsCompanion(
      id: Value(id),
      qrCode:
          qrCode == null && nullToAbsent ? const Value.absent() : Value(qrCode),
      kind: Value(kind),
      ownership: Value(ownership),
      stockClass: Value(stockClass),
      weight: Value(weight),
      itemCount: Value(itemCount),
      material: Value(material),
      materialSpec: materialSpec == null && nullToAbsent
          ? const Value.absent()
          : Value(materialSpec),
      partyName: partyName == null && nullToAbsent
          ? const Value.absent()
          : Value(partyName),
      driverName: driverName == null && nullToAbsent
          ? const Value.absent()
          : Value(driverName),
      vehicleNumber: vehicleNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(vehicleNumber),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      warehouseId: warehouseId == null && nullToAbsent
          ? const Value.absent()
          : Value(warehouseId),
      returnOf: returnOf == null && nullToAbsent
          ? const Value.absent()
          : Value(returnOf),
      returnReason: returnReason == null && nullToAbsent
          ? const Value.absent()
          : Value(returnReason),
      transferId: transferId == null && nullToAbsent
          ? const Value.absent()
          : Value(transferId),
      invoiceNumber: invoiceNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(invoiceNumber),
      rollingJobId: rollingJobId == null && nullToAbsent
          ? const Value.absent()
          : Value(rollingJobId),
      sourceMovementId: sourceMovementId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceMovementId),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      createdByName: createdByName == null && nullToAbsent
          ? const Value.absent()
          : Value(createdByName),
      imageUrl: imageUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(imageUrl),
      localImagePath: localImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(localImagePath),
      verified: Value(verified),
      verifiedAt: verifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedAt),
      verifiedByName: verifiedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedByName),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Movement.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Movement(
      id: serializer.fromJson<String>(json['id']),
      qrCode: serializer.fromJson<String?>(json['qrCode']),
      kind: serializer.fromJson<String>(json['kind']),
      ownership: serializer.fromJson<String>(json['ownership']),
      stockClass: serializer.fromJson<String>(json['stockClass']),
      weight: serializer.fromJson<double>(json['weight']),
      itemCount: serializer.fromJson<int>(json['itemCount']),
      material: serializer.fromJson<String>(json['material']),
      materialSpec: serializer.fromJson<String?>(json['materialSpec']),
      partyName: serializer.fromJson<String?>(json['partyName']),
      driverName: serializer.fromJson<String?>(json['driverName']),
      vehicleNumber: serializer.fromJson<String?>(json['vehicleNumber']),
      notes: serializer.fromJson<String?>(json['notes']),
      warehouseId: serializer.fromJson<String?>(json['warehouseId']),
      returnOf: serializer.fromJson<String?>(json['returnOf']),
      returnReason: serializer.fromJson<String?>(json['returnReason']),
      transferId: serializer.fromJson<String?>(json['transferId']),
      invoiceNumber: serializer.fromJson<String?>(json['invoiceNumber']),
      rollingJobId: serializer.fromJson<String?>(json['rollingJobId']),
      sourceMovementId: serializer.fromJson<String?>(json['sourceMovementId']),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      createdByName: serializer.fromJson<String?>(json['createdByName']),
      imageUrl: serializer.fromJson<String?>(json['imageUrl']),
      localImagePath: serializer.fromJson<String?>(json['localImagePath']),
      verified: serializer.fromJson<bool>(json['verified']),
      verifiedAt: serializer.fromJson<DateTime?>(json['verifiedAt']),
      verifiedByName: serializer.fromJson<String?>(json['verifiedByName']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'qrCode': serializer.toJson<String?>(qrCode),
      'kind': serializer.toJson<String>(kind),
      'ownership': serializer.toJson<String>(ownership),
      'stockClass': serializer.toJson<String>(stockClass),
      'weight': serializer.toJson<double>(weight),
      'itemCount': serializer.toJson<int>(itemCount),
      'material': serializer.toJson<String>(material),
      'materialSpec': serializer.toJson<String?>(materialSpec),
      'partyName': serializer.toJson<String?>(partyName),
      'driverName': serializer.toJson<String?>(driverName),
      'vehicleNumber': serializer.toJson<String?>(vehicleNumber),
      'notes': serializer.toJson<String?>(notes),
      'warehouseId': serializer.toJson<String?>(warehouseId),
      'returnOf': serializer.toJson<String?>(returnOf),
      'returnReason': serializer.toJson<String?>(returnReason),
      'transferId': serializer.toJson<String?>(transferId),
      'invoiceNumber': serializer.toJson<String?>(invoiceNumber),
      'rollingJobId': serializer.toJson<String?>(rollingJobId),
      'sourceMovementId': serializer.toJson<String?>(sourceMovementId),
      'createdBy': serializer.toJson<String?>(createdBy),
      'createdByName': serializer.toJson<String?>(createdByName),
      'imageUrl': serializer.toJson<String?>(imageUrl),
      'localImagePath': serializer.toJson<String?>(localImagePath),
      'verified': serializer.toJson<bool>(verified),
      'verifiedAt': serializer.toJson<DateTime?>(verifiedAt),
      'verifiedByName': serializer.toJson<String?>(verifiedByName),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Movement copyWith(
          {String? id,
          Value<String?> qrCode = const Value.absent(),
          String? kind,
          String? ownership,
          String? stockClass,
          double? weight,
          int? itemCount,
          String? material,
          Value<String?> materialSpec = const Value.absent(),
          Value<String?> partyName = const Value.absent(),
          Value<String?> driverName = const Value.absent(),
          Value<String?> vehicleNumber = const Value.absent(),
          Value<String?> notes = const Value.absent(),
          Value<String?> warehouseId = const Value.absent(),
          Value<String?> returnOf = const Value.absent(),
          Value<String?> returnReason = const Value.absent(),
          Value<String?> transferId = const Value.absent(),
          Value<String?> invoiceNumber = const Value.absent(),
          Value<String?> rollingJobId = const Value.absent(),
          Value<String?> sourceMovementId = const Value.absent(),
          Value<String?> createdBy = const Value.absent(),
          Value<String?> createdByName = const Value.absent(),
          Value<String?> imageUrl = const Value.absent(),
          Value<String?> localImagePath = const Value.absent(),
          bool? verified,
          Value<DateTime?> verifiedAt = const Value.absent(),
          Value<String?> verifiedByName = const Value.absent(),
          String? syncStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      Movement(
        id: id ?? this.id,
        qrCode: qrCode.present ? qrCode.value : this.qrCode,
        kind: kind ?? this.kind,
        ownership: ownership ?? this.ownership,
        stockClass: stockClass ?? this.stockClass,
        weight: weight ?? this.weight,
        itemCount: itemCount ?? this.itemCount,
        material: material ?? this.material,
        materialSpec:
            materialSpec.present ? materialSpec.value : this.materialSpec,
        partyName: partyName.present ? partyName.value : this.partyName,
        driverName: driverName.present ? driverName.value : this.driverName,
        vehicleNumber:
            vehicleNumber.present ? vehicleNumber.value : this.vehicleNumber,
        notes: notes.present ? notes.value : this.notes,
        warehouseId: warehouseId.present ? warehouseId.value : this.warehouseId,
        returnOf: returnOf.present ? returnOf.value : this.returnOf,
        returnReason:
            returnReason.present ? returnReason.value : this.returnReason,
        transferId: transferId.present ? transferId.value : this.transferId,
        invoiceNumber:
            invoiceNumber.present ? invoiceNumber.value : this.invoiceNumber,
        rollingJobId:
            rollingJobId.present ? rollingJobId.value : this.rollingJobId,
        sourceMovementId: sourceMovementId.present
            ? sourceMovementId.value
            : this.sourceMovementId,
        createdBy: createdBy.present ? createdBy.value : this.createdBy,
        createdByName:
            createdByName.present ? createdByName.value : this.createdByName,
        imageUrl: imageUrl.present ? imageUrl.value : this.imageUrl,
        localImagePath:
            localImagePath.present ? localImagePath.value : this.localImagePath,
        verified: verified ?? this.verified,
        verifiedAt: verifiedAt.present ? verifiedAt.value : this.verifiedAt,
        verifiedByName:
            verifiedByName.present ? verifiedByName.value : this.verifiedByName,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Movement copyWithCompanion(MovementsCompanion data) {
    return Movement(
      id: data.id.present ? data.id.value : this.id,
      qrCode: data.qrCode.present ? data.qrCode.value : this.qrCode,
      kind: data.kind.present ? data.kind.value : this.kind,
      ownership: data.ownership.present ? data.ownership.value : this.ownership,
      stockClass:
          data.stockClass.present ? data.stockClass.value : this.stockClass,
      weight: data.weight.present ? data.weight.value : this.weight,
      itemCount: data.itemCount.present ? data.itemCount.value : this.itemCount,
      material: data.material.present ? data.material.value : this.material,
      materialSpec: data.materialSpec.present
          ? data.materialSpec.value
          : this.materialSpec,
      partyName: data.partyName.present ? data.partyName.value : this.partyName,
      driverName:
          data.driverName.present ? data.driverName.value : this.driverName,
      vehicleNumber: data.vehicleNumber.present
          ? data.vehicleNumber.value
          : this.vehicleNumber,
      notes: data.notes.present ? data.notes.value : this.notes,
      warehouseId:
          data.warehouseId.present ? data.warehouseId.value : this.warehouseId,
      returnOf: data.returnOf.present ? data.returnOf.value : this.returnOf,
      returnReason: data.returnReason.present
          ? data.returnReason.value
          : this.returnReason,
      transferId:
          data.transferId.present ? data.transferId.value : this.transferId,
      invoiceNumber: data.invoiceNumber.present
          ? data.invoiceNumber.value
          : this.invoiceNumber,
      rollingJobId: data.rollingJobId.present
          ? data.rollingJobId.value
          : this.rollingJobId,
      sourceMovementId: data.sourceMovementId.present
          ? data.sourceMovementId.value
          : this.sourceMovementId,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      imageUrl: data.imageUrl.present ? data.imageUrl.value : this.imageUrl,
      localImagePath: data.localImagePath.present
          ? data.localImagePath.value
          : this.localImagePath,
      verified: data.verified.present ? data.verified.value : this.verified,
      verifiedAt:
          data.verifiedAt.present ? data.verifiedAt.value : this.verifiedAt,
      verifiedByName: data.verifiedByName.present
          ? data.verifiedByName.value
          : this.verifiedByName,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Movement(')
          ..write('id: $id, ')
          ..write('qrCode: $qrCode, ')
          ..write('kind: $kind, ')
          ..write('ownership: $ownership, ')
          ..write('stockClass: $stockClass, ')
          ..write('weight: $weight, ')
          ..write('itemCount: $itemCount, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('partyName: $partyName, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('returnOf: $returnOf, ')
          ..write('returnReason: $returnReason, ')
          ..write('transferId: $transferId, ')
          ..write('invoiceNumber: $invoiceNumber, ')
          ..write('rollingJobId: $rollingJobId, ')
          ..write('sourceMovementId: $sourceMovementId, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('localImagePath: $localImagePath, ')
          ..write('verified: $verified, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('verifiedByName: $verifiedByName, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        qrCode,
        kind,
        ownership,
        stockClass,
        weight,
        itemCount,
        material,
        materialSpec,
        partyName,
        driverName,
        vehicleNumber,
        notes,
        warehouseId,
        returnOf,
        returnReason,
        transferId,
        invoiceNumber,
        rollingJobId,
        sourceMovementId,
        createdBy,
        createdByName,
        imageUrl,
        localImagePath,
        verified,
        verifiedAt,
        verifiedByName,
        syncStatus,
        createdAt,
        updatedAt
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Movement &&
          other.id == this.id &&
          other.qrCode == this.qrCode &&
          other.kind == this.kind &&
          other.ownership == this.ownership &&
          other.stockClass == this.stockClass &&
          other.weight == this.weight &&
          other.itemCount == this.itemCount &&
          other.material == this.material &&
          other.materialSpec == this.materialSpec &&
          other.partyName == this.partyName &&
          other.driverName == this.driverName &&
          other.vehicleNumber == this.vehicleNumber &&
          other.notes == this.notes &&
          other.warehouseId == this.warehouseId &&
          other.returnOf == this.returnOf &&
          other.returnReason == this.returnReason &&
          other.transferId == this.transferId &&
          other.invoiceNumber == this.invoiceNumber &&
          other.rollingJobId == this.rollingJobId &&
          other.sourceMovementId == this.sourceMovementId &&
          other.createdBy == this.createdBy &&
          other.createdByName == this.createdByName &&
          other.imageUrl == this.imageUrl &&
          other.localImagePath == this.localImagePath &&
          other.verified == this.verified &&
          other.verifiedAt == this.verifiedAt &&
          other.verifiedByName == this.verifiedByName &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class MovementsCompanion extends UpdateCompanion<Movement> {
  final Value<String> id;
  final Value<String?> qrCode;
  final Value<String> kind;
  final Value<String> ownership;
  final Value<String> stockClass;
  final Value<double> weight;
  final Value<int> itemCount;
  final Value<String> material;
  final Value<String?> materialSpec;
  final Value<String?> partyName;
  final Value<String?> driverName;
  final Value<String?> vehicleNumber;
  final Value<String?> notes;
  final Value<String?> warehouseId;
  final Value<String?> returnOf;
  final Value<String?> returnReason;
  final Value<String?> transferId;
  final Value<String?> invoiceNumber;
  final Value<String?> rollingJobId;
  final Value<String?> sourceMovementId;
  final Value<String?> createdBy;
  final Value<String?> createdByName;
  final Value<String?> imageUrl;
  final Value<String?> localImagePath;
  final Value<bool> verified;
  final Value<DateTime?> verifiedAt;
  final Value<String?> verifiedByName;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MovementsCompanion({
    this.id = const Value.absent(),
    this.qrCode = const Value.absent(),
    this.kind = const Value.absent(),
    this.ownership = const Value.absent(),
    this.stockClass = const Value.absent(),
    this.weight = const Value.absent(),
    this.itemCount = const Value.absent(),
    this.material = const Value.absent(),
    this.materialSpec = const Value.absent(),
    this.partyName = const Value.absent(),
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.returnOf = const Value.absent(),
    this.returnReason = const Value.absent(),
    this.transferId = const Value.absent(),
    this.invoiceNumber = const Value.absent(),
    this.rollingJobId = const Value.absent(),
    this.sourceMovementId = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.localImagePath = const Value.absent(),
    this.verified = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.verifiedByName = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MovementsCompanion.insert({
    required String id,
    this.qrCode = const Value.absent(),
    required String kind,
    this.ownership = const Value.absent(),
    this.stockClass = const Value.absent(),
    required double weight,
    this.itemCount = const Value.absent(),
    required String material,
    this.materialSpec = const Value.absent(),
    this.partyName = const Value.absent(),
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.returnOf = const Value.absent(),
    this.returnReason = const Value.absent(),
    this.transferId = const Value.absent(),
    this.invoiceNumber = const Value.absent(),
    this.rollingJobId = const Value.absent(),
    this.sourceMovementId = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.localImagePath = const Value.absent(),
    this.verified = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.verifiedByName = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        kind = Value(kind),
        weight = Value(weight),
        material = Value(material);
  static Insertable<Movement> custom({
    Expression<String>? id,
    Expression<String>? qrCode,
    Expression<String>? kind,
    Expression<String>? ownership,
    Expression<String>? stockClass,
    Expression<double>? weight,
    Expression<int>? itemCount,
    Expression<String>? material,
    Expression<String>? materialSpec,
    Expression<String>? partyName,
    Expression<String>? driverName,
    Expression<String>? vehicleNumber,
    Expression<String>? notes,
    Expression<String>? warehouseId,
    Expression<String>? returnOf,
    Expression<String>? returnReason,
    Expression<String>? transferId,
    Expression<String>? invoiceNumber,
    Expression<String>? rollingJobId,
    Expression<String>? sourceMovementId,
    Expression<String>? createdBy,
    Expression<String>? createdByName,
    Expression<String>? imageUrl,
    Expression<String>? localImagePath,
    Expression<bool>? verified,
    Expression<DateTime>? verifiedAt,
    Expression<String>? verifiedByName,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (qrCode != null) 'qr_code': qrCode,
      if (kind != null) 'kind': kind,
      if (ownership != null) 'ownership': ownership,
      if (stockClass != null) 'stock_class': stockClass,
      if (weight != null) 'weight': weight,
      if (itemCount != null) 'item_count': itemCount,
      if (material != null) 'material': material,
      if (materialSpec != null) 'material_spec': materialSpec,
      if (partyName != null) 'party_name': partyName,
      if (driverName != null) 'driver_name': driverName,
      if (vehicleNumber != null) 'vehicle_number': vehicleNumber,
      if (notes != null) 'notes': notes,
      if (warehouseId != null) 'warehouse_id': warehouseId,
      if (returnOf != null) 'return_of': returnOf,
      if (returnReason != null) 'return_reason': returnReason,
      if (transferId != null) 'transfer_id': transferId,
      if (invoiceNumber != null) 'invoice_number': invoiceNumber,
      if (rollingJobId != null) 'rolling_job_id': rollingJobId,
      if (sourceMovementId != null) 'source_movement_id': sourceMovementId,
      if (createdBy != null) 'created_by': createdBy,
      if (createdByName != null) 'created_by_name': createdByName,
      if (imageUrl != null) 'image_url': imageUrl,
      if (localImagePath != null) 'local_image_path': localImagePath,
      if (verified != null) 'verified': verified,
      if (verifiedAt != null) 'verified_at': verifiedAt,
      if (verifiedByName != null) 'verified_by_name': verifiedByName,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MovementsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? qrCode,
      Value<String>? kind,
      Value<String>? ownership,
      Value<String>? stockClass,
      Value<double>? weight,
      Value<int>? itemCount,
      Value<String>? material,
      Value<String?>? materialSpec,
      Value<String?>? partyName,
      Value<String?>? driverName,
      Value<String?>? vehicleNumber,
      Value<String?>? notes,
      Value<String?>? warehouseId,
      Value<String?>? returnOf,
      Value<String?>? returnReason,
      Value<String?>? transferId,
      Value<String?>? invoiceNumber,
      Value<String?>? rollingJobId,
      Value<String?>? sourceMovementId,
      Value<String?>? createdBy,
      Value<String?>? createdByName,
      Value<String?>? imageUrl,
      Value<String?>? localImagePath,
      Value<bool>? verified,
      Value<DateTime?>? verifiedAt,
      Value<String?>? verifiedByName,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return MovementsCompanion(
      id: id ?? this.id,
      qrCode: qrCode ?? this.qrCode,
      kind: kind ?? this.kind,
      ownership: ownership ?? this.ownership,
      stockClass: stockClass ?? this.stockClass,
      weight: weight ?? this.weight,
      itemCount: itemCount ?? this.itemCount,
      material: material ?? this.material,
      materialSpec: materialSpec ?? this.materialSpec,
      partyName: partyName ?? this.partyName,
      driverName: driverName ?? this.driverName,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      notes: notes ?? this.notes,
      warehouseId: warehouseId ?? this.warehouseId,
      returnOf: returnOf ?? this.returnOf,
      returnReason: returnReason ?? this.returnReason,
      transferId: transferId ?? this.transferId,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      rollingJobId: rollingJobId ?? this.rollingJobId,
      sourceMovementId: sourceMovementId ?? this.sourceMovementId,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      imageUrl: imageUrl ?? this.imageUrl,
      localImagePath: localImagePath ?? this.localImagePath,
      verified: verified ?? this.verified,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      verifiedByName: verifiedByName ?? this.verifiedByName,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (qrCode.present) {
      map['qr_code'] = Variable<String>(qrCode.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (ownership.present) {
      map['ownership'] = Variable<String>(ownership.value);
    }
    if (stockClass.present) {
      map['stock_class'] = Variable<String>(stockClass.value);
    }
    if (weight.present) {
      map['weight'] = Variable<double>(weight.value);
    }
    if (itemCount.present) {
      map['item_count'] = Variable<int>(itemCount.value);
    }
    if (material.present) {
      map['material'] = Variable<String>(material.value);
    }
    if (materialSpec.present) {
      map['material_spec'] = Variable<String>(materialSpec.value);
    }
    if (partyName.present) {
      map['party_name'] = Variable<String>(partyName.value);
    }
    if (driverName.present) {
      map['driver_name'] = Variable<String>(driverName.value);
    }
    if (vehicleNumber.present) {
      map['vehicle_number'] = Variable<String>(vehicleNumber.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (warehouseId.present) {
      map['warehouse_id'] = Variable<String>(warehouseId.value);
    }
    if (returnOf.present) {
      map['return_of'] = Variable<String>(returnOf.value);
    }
    if (returnReason.present) {
      map['return_reason'] = Variable<String>(returnReason.value);
    }
    if (transferId.present) {
      map['transfer_id'] = Variable<String>(transferId.value);
    }
    if (invoiceNumber.present) {
      map['invoice_number'] = Variable<String>(invoiceNumber.value);
    }
    if (rollingJobId.present) {
      map['rolling_job_id'] = Variable<String>(rollingJobId.value);
    }
    if (sourceMovementId.present) {
      map['source_movement_id'] = Variable<String>(sourceMovementId.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (imageUrl.present) {
      map['image_url'] = Variable<String>(imageUrl.value);
    }
    if (localImagePath.present) {
      map['local_image_path'] = Variable<String>(localImagePath.value);
    }
    if (verified.present) {
      map['verified'] = Variable<bool>(verified.value);
    }
    if (verifiedAt.present) {
      map['verified_at'] = Variable<DateTime>(verifiedAt.value);
    }
    if (verifiedByName.present) {
      map['verified_by_name'] = Variable<String>(verifiedByName.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MovementsCompanion(')
          ..write('id: $id, ')
          ..write('qrCode: $qrCode, ')
          ..write('kind: $kind, ')
          ..write('ownership: $ownership, ')
          ..write('stockClass: $stockClass, ')
          ..write('weight: $weight, ')
          ..write('itemCount: $itemCount, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('partyName: $partyName, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('returnOf: $returnOf, ')
          ..write('returnReason: $returnReason, ')
          ..write('transferId: $transferId, ')
          ..write('invoiceNumber: $invoiceNumber, ')
          ..write('rollingJobId: $rollingJobId, ')
          ..write('sourceMovementId: $sourceMovementId, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('localImagePath: $localImagePath, ')
          ..write('verified: $verified, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('verifiedByName: $verifiedByName, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InvoicesTable extends Invoices with TableInfo<$InvoicesTable, Invoice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InvoicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _invoiceNumberMeta =
      const VerificationMeta('invoiceNumber');
  @override
  late final GeneratedColumn<String> invoiceNumber = GeneratedColumn<String>(
      'invoice_number', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _customerNameMeta =
      const VerificationMeta('customerName');
  @override
  late final GeneratedColumn<String> customerName = GeneratedColumn<String>(
      'customer_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _driverNameMeta =
      const VerificationMeta('driverName');
  @override
  late final GeneratedColumn<String> driverName = GeneratedColumn<String>(
      'driver_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _vehicleNumberMeta =
      const VerificationMeta('vehicleNumber');
  @override
  late final GeneratedColumn<String> vehicleNumber = GeneratedColumn<String>(
      'vehicle_number', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdByNameMeta =
      const VerificationMeta('createdByName');
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
      'created_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _totalMeta = const VerificationMeta('total');
  @override
  late final GeneratedColumn<double> total = GeneratedColumn<double>(
      'total', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _pricedMeta = const VerificationMeta('priced');
  @override
  late final GeneratedColumn<bool> priced = GeneratedColumn<bool>(
      'priced', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("priced" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _pricedTotalMeta =
      const VerificationMeta('pricedTotal');
  @override
  late final GeneratedColumn<double> pricedTotal = GeneratedColumn<double>(
      'priced_total', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _pricedByNameMeta =
      const VerificationMeta('pricedByName');
  @override
  late final GeneratedColumn<String> pricedByName = GeneratedColumn<String>(
      'priced_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _pricedAtMeta =
      const VerificationMeta('pricedAt');
  @override
  late final GeneratedColumn<DateTime> pricedAt = GeneratedColumn<DateTime>(
      'priced_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _verifiedMeta =
      const VerificationMeta('verified');
  @override
  late final GeneratedColumn<bool> verified = GeneratedColumn<bool>(
      'verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("verified" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _verifiedAtMeta =
      const VerificationMeta('verifiedAt');
  @override
  late final GeneratedColumn<DateTime> verifiedAt = GeneratedColumn<DateTime>(
      'verified_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _verifiedByNameMeta =
      const VerificationMeta('verifiedByName');
  @override
  late final GeneratedColumn<String> verifiedByName = GeneratedColumn<String>(
      'verified_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _warehouseIdMeta =
      const VerificationMeta('warehouseId');
  @override
  late final GeneratedColumn<String> warehouseId = GeneratedColumn<String>(
      'warehouse_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        invoiceNumber,
        customerName,
        driverName,
        vehicleNumber,
        notes,
        createdByName,
        total,
        priced,
        pricedTotal,
        pricedByName,
        pricedAt,
        verified,
        verifiedAt,
        verifiedByName,
        warehouseId,
        syncStatus,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'invoices';
  @override
  VerificationContext validateIntegrity(Insertable<Invoice> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('invoice_number')) {
      context.handle(
          _invoiceNumberMeta,
          invoiceNumber.isAcceptableOrUnknown(
              data['invoice_number']!, _invoiceNumberMeta));
    }
    if (data.containsKey('customer_name')) {
      context.handle(
          _customerNameMeta,
          customerName.isAcceptableOrUnknown(
              data['customer_name']!, _customerNameMeta));
    } else if (isInserting) {
      context.missing(_customerNameMeta);
    }
    if (data.containsKey('driver_name')) {
      context.handle(
          _driverNameMeta,
          driverName.isAcceptableOrUnknown(
              data['driver_name']!, _driverNameMeta));
    }
    if (data.containsKey('vehicle_number')) {
      context.handle(
          _vehicleNumberMeta,
          vehicleNumber.isAcceptableOrUnknown(
              data['vehicle_number']!, _vehicleNumberMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
          _createdByNameMeta,
          createdByName.isAcceptableOrUnknown(
              data['created_by_name']!, _createdByNameMeta));
    }
    if (data.containsKey('total')) {
      context.handle(
          _totalMeta, total.isAcceptableOrUnknown(data['total']!, _totalMeta));
    }
    if (data.containsKey('priced')) {
      context.handle(_pricedMeta,
          priced.isAcceptableOrUnknown(data['priced']!, _pricedMeta));
    }
    if (data.containsKey('priced_total')) {
      context.handle(
          _pricedTotalMeta,
          pricedTotal.isAcceptableOrUnknown(
              data['priced_total']!, _pricedTotalMeta));
    }
    if (data.containsKey('priced_by_name')) {
      context.handle(
          _pricedByNameMeta,
          pricedByName.isAcceptableOrUnknown(
              data['priced_by_name']!, _pricedByNameMeta));
    }
    if (data.containsKey('priced_at')) {
      context.handle(_pricedAtMeta,
          pricedAt.isAcceptableOrUnknown(data['priced_at']!, _pricedAtMeta));
    }
    if (data.containsKey('verified')) {
      context.handle(_verifiedMeta,
          verified.isAcceptableOrUnknown(data['verified']!, _verifiedMeta));
    }
    if (data.containsKey('verified_at')) {
      context.handle(
          _verifiedAtMeta,
          verifiedAt.isAcceptableOrUnknown(
              data['verified_at']!, _verifiedAtMeta));
    }
    if (data.containsKey('verified_by_name')) {
      context.handle(
          _verifiedByNameMeta,
          verifiedByName.isAcceptableOrUnknown(
              data['verified_by_name']!, _verifiedByNameMeta));
    }
    if (data.containsKey('warehouse_id')) {
      context.handle(
          _warehouseIdMeta,
          warehouseId.isAcceptableOrUnknown(
              data['warehouse_id']!, _warehouseIdMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Invoice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Invoice(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      invoiceNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}invoice_number']),
      customerName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer_name'])!,
      driverName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}driver_name']),
      vehicleNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_number']),
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      createdByName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_by_name']),
      total: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}total'])!,
      priced: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}priced'])!,
      pricedTotal: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}priced_total']),
      pricedByName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}priced_by_name']),
      pricedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}priced_at']),
      verified: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}verified'])!,
      verifiedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}verified_at']),
      verifiedByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}verified_by_name']),
      warehouseId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warehouse_id']),
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $InvoicesTable createAlias(String alias) {
    return $InvoicesTable(attachedDatabase, alias);
  }
}

class Invoice extends DataClass implements Insertable<Invoice> {
  final String id;
  final String? invoiceNumber;
  final String customerName;
  final String? driverName;
  final String? vehicleNumber;
  final String? notes;
  final String? createdByName;
  final double total;
  final bool priced;
  final double? pricedTotal;
  final String? pricedByName;
  final DateTime? pricedAt;
  final bool verified;
  final DateTime? verifiedAt;
  final String? verifiedByName;
  final String? warehouseId;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Invoice(
      {required this.id,
      this.invoiceNumber,
      required this.customerName,
      this.driverName,
      this.vehicleNumber,
      this.notes,
      this.createdByName,
      required this.total,
      required this.priced,
      this.pricedTotal,
      this.pricedByName,
      this.pricedAt,
      required this.verified,
      this.verifiedAt,
      this.verifiedByName,
      this.warehouseId,
      required this.syncStatus,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || invoiceNumber != null) {
      map['invoice_number'] = Variable<String>(invoiceNumber);
    }
    map['customer_name'] = Variable<String>(customerName);
    if (!nullToAbsent || driverName != null) {
      map['driver_name'] = Variable<String>(driverName);
    }
    if (!nullToAbsent || vehicleNumber != null) {
      map['vehicle_number'] = Variable<String>(vehicleNumber);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || createdByName != null) {
      map['created_by_name'] = Variable<String>(createdByName);
    }
    map['total'] = Variable<double>(total);
    map['priced'] = Variable<bool>(priced);
    if (!nullToAbsent || pricedTotal != null) {
      map['priced_total'] = Variable<double>(pricedTotal);
    }
    if (!nullToAbsent || pricedByName != null) {
      map['priced_by_name'] = Variable<String>(pricedByName);
    }
    if (!nullToAbsent || pricedAt != null) {
      map['priced_at'] = Variable<DateTime>(pricedAt);
    }
    map['verified'] = Variable<bool>(verified);
    if (!nullToAbsent || verifiedAt != null) {
      map['verified_at'] = Variable<DateTime>(verifiedAt);
    }
    if (!nullToAbsent || verifiedByName != null) {
      map['verified_by_name'] = Variable<String>(verifiedByName);
    }
    if (!nullToAbsent || warehouseId != null) {
      map['warehouse_id'] = Variable<String>(warehouseId);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  InvoicesCompanion toCompanion(bool nullToAbsent) {
    return InvoicesCompanion(
      id: Value(id),
      invoiceNumber: invoiceNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(invoiceNumber),
      customerName: Value(customerName),
      driverName: driverName == null && nullToAbsent
          ? const Value.absent()
          : Value(driverName),
      vehicleNumber: vehicleNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(vehicleNumber),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      createdByName: createdByName == null && nullToAbsent
          ? const Value.absent()
          : Value(createdByName),
      total: Value(total),
      priced: Value(priced),
      pricedTotal: pricedTotal == null && nullToAbsent
          ? const Value.absent()
          : Value(pricedTotal),
      pricedByName: pricedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(pricedByName),
      pricedAt: pricedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(pricedAt),
      verified: Value(verified),
      verifiedAt: verifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedAt),
      verifiedByName: verifiedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedByName),
      warehouseId: warehouseId == null && nullToAbsent
          ? const Value.absent()
          : Value(warehouseId),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Invoice.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Invoice(
      id: serializer.fromJson<String>(json['id']),
      invoiceNumber: serializer.fromJson<String?>(json['invoiceNumber']),
      customerName: serializer.fromJson<String>(json['customerName']),
      driverName: serializer.fromJson<String?>(json['driverName']),
      vehicleNumber: serializer.fromJson<String?>(json['vehicleNumber']),
      notes: serializer.fromJson<String?>(json['notes']),
      createdByName: serializer.fromJson<String?>(json['createdByName']),
      total: serializer.fromJson<double>(json['total']),
      priced: serializer.fromJson<bool>(json['priced']),
      pricedTotal: serializer.fromJson<double?>(json['pricedTotal']),
      pricedByName: serializer.fromJson<String?>(json['pricedByName']),
      pricedAt: serializer.fromJson<DateTime?>(json['pricedAt']),
      verified: serializer.fromJson<bool>(json['verified']),
      verifiedAt: serializer.fromJson<DateTime?>(json['verifiedAt']),
      verifiedByName: serializer.fromJson<String?>(json['verifiedByName']),
      warehouseId: serializer.fromJson<String?>(json['warehouseId']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'invoiceNumber': serializer.toJson<String?>(invoiceNumber),
      'customerName': serializer.toJson<String>(customerName),
      'driverName': serializer.toJson<String?>(driverName),
      'vehicleNumber': serializer.toJson<String?>(vehicleNumber),
      'notes': serializer.toJson<String?>(notes),
      'createdByName': serializer.toJson<String?>(createdByName),
      'total': serializer.toJson<double>(total),
      'priced': serializer.toJson<bool>(priced),
      'pricedTotal': serializer.toJson<double?>(pricedTotal),
      'pricedByName': serializer.toJson<String?>(pricedByName),
      'pricedAt': serializer.toJson<DateTime?>(pricedAt),
      'verified': serializer.toJson<bool>(verified),
      'verifiedAt': serializer.toJson<DateTime?>(verifiedAt),
      'verifiedByName': serializer.toJson<String?>(verifiedByName),
      'warehouseId': serializer.toJson<String?>(warehouseId),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Invoice copyWith(
          {String? id,
          Value<String?> invoiceNumber = const Value.absent(),
          String? customerName,
          Value<String?> driverName = const Value.absent(),
          Value<String?> vehicleNumber = const Value.absent(),
          Value<String?> notes = const Value.absent(),
          Value<String?> createdByName = const Value.absent(),
          double? total,
          bool? priced,
          Value<double?> pricedTotal = const Value.absent(),
          Value<String?> pricedByName = const Value.absent(),
          Value<DateTime?> pricedAt = const Value.absent(),
          bool? verified,
          Value<DateTime?> verifiedAt = const Value.absent(),
          Value<String?> verifiedByName = const Value.absent(),
          Value<String?> warehouseId = const Value.absent(),
          String? syncStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      Invoice(
        id: id ?? this.id,
        invoiceNumber:
            invoiceNumber.present ? invoiceNumber.value : this.invoiceNumber,
        customerName: customerName ?? this.customerName,
        driverName: driverName.present ? driverName.value : this.driverName,
        vehicleNumber:
            vehicleNumber.present ? vehicleNumber.value : this.vehicleNumber,
        notes: notes.present ? notes.value : this.notes,
        createdByName:
            createdByName.present ? createdByName.value : this.createdByName,
        total: total ?? this.total,
        priced: priced ?? this.priced,
        pricedTotal: pricedTotal.present ? pricedTotal.value : this.pricedTotal,
        pricedByName:
            pricedByName.present ? pricedByName.value : this.pricedByName,
        pricedAt: pricedAt.present ? pricedAt.value : this.pricedAt,
        verified: verified ?? this.verified,
        verifiedAt: verifiedAt.present ? verifiedAt.value : this.verifiedAt,
        verifiedByName:
            verifiedByName.present ? verifiedByName.value : this.verifiedByName,
        warehouseId: warehouseId.present ? warehouseId.value : this.warehouseId,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Invoice copyWithCompanion(InvoicesCompanion data) {
    return Invoice(
      id: data.id.present ? data.id.value : this.id,
      invoiceNumber: data.invoiceNumber.present
          ? data.invoiceNumber.value
          : this.invoiceNumber,
      customerName: data.customerName.present
          ? data.customerName.value
          : this.customerName,
      driverName:
          data.driverName.present ? data.driverName.value : this.driverName,
      vehicleNumber: data.vehicleNumber.present
          ? data.vehicleNumber.value
          : this.vehicleNumber,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      total: data.total.present ? data.total.value : this.total,
      priced: data.priced.present ? data.priced.value : this.priced,
      pricedTotal:
          data.pricedTotal.present ? data.pricedTotal.value : this.pricedTotal,
      pricedByName: data.pricedByName.present
          ? data.pricedByName.value
          : this.pricedByName,
      pricedAt: data.pricedAt.present ? data.pricedAt.value : this.pricedAt,
      verified: data.verified.present ? data.verified.value : this.verified,
      verifiedAt:
          data.verifiedAt.present ? data.verifiedAt.value : this.verifiedAt,
      verifiedByName: data.verifiedByName.present
          ? data.verifiedByName.value
          : this.verifiedByName,
      warehouseId:
          data.warehouseId.present ? data.warehouseId.value : this.warehouseId,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Invoice(')
          ..write('id: $id, ')
          ..write('invoiceNumber: $invoiceNumber, ')
          ..write('customerName: $customerName, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('createdByName: $createdByName, ')
          ..write('total: $total, ')
          ..write('priced: $priced, ')
          ..write('pricedTotal: $pricedTotal, ')
          ..write('pricedByName: $pricedByName, ')
          ..write('pricedAt: $pricedAt, ')
          ..write('verified: $verified, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('verifiedByName: $verifiedByName, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      invoiceNumber,
      customerName,
      driverName,
      vehicleNumber,
      notes,
      createdByName,
      total,
      priced,
      pricedTotal,
      pricedByName,
      pricedAt,
      verified,
      verifiedAt,
      verifiedByName,
      warehouseId,
      syncStatus,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Invoice &&
          other.id == this.id &&
          other.invoiceNumber == this.invoiceNumber &&
          other.customerName == this.customerName &&
          other.driverName == this.driverName &&
          other.vehicleNumber == this.vehicleNumber &&
          other.notes == this.notes &&
          other.createdByName == this.createdByName &&
          other.total == this.total &&
          other.priced == this.priced &&
          other.pricedTotal == this.pricedTotal &&
          other.pricedByName == this.pricedByName &&
          other.pricedAt == this.pricedAt &&
          other.verified == this.verified &&
          other.verifiedAt == this.verifiedAt &&
          other.verifiedByName == this.verifiedByName &&
          other.warehouseId == this.warehouseId &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class InvoicesCompanion extends UpdateCompanion<Invoice> {
  final Value<String> id;
  final Value<String?> invoiceNumber;
  final Value<String> customerName;
  final Value<String?> driverName;
  final Value<String?> vehicleNumber;
  final Value<String?> notes;
  final Value<String?> createdByName;
  final Value<double> total;
  final Value<bool> priced;
  final Value<double?> pricedTotal;
  final Value<String?> pricedByName;
  final Value<DateTime?> pricedAt;
  final Value<bool> verified;
  final Value<DateTime?> verifiedAt;
  final Value<String?> verifiedByName;
  final Value<String?> warehouseId;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const InvoicesCompanion({
    this.id = const Value.absent(),
    this.invoiceNumber = const Value.absent(),
    this.customerName = const Value.absent(),
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.total = const Value.absent(),
    this.priced = const Value.absent(),
    this.pricedTotal = const Value.absent(),
    this.pricedByName = const Value.absent(),
    this.pricedAt = const Value.absent(),
    this.verified = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.verifiedByName = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InvoicesCompanion.insert({
    required String id,
    this.invoiceNumber = const Value.absent(),
    required String customerName,
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.total = const Value.absent(),
    this.priced = const Value.absent(),
    this.pricedTotal = const Value.absent(),
    this.pricedByName = const Value.absent(),
    this.pricedAt = const Value.absent(),
    this.verified = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.verifiedByName = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        customerName = Value(customerName);
  static Insertable<Invoice> custom({
    Expression<String>? id,
    Expression<String>? invoiceNumber,
    Expression<String>? customerName,
    Expression<String>? driverName,
    Expression<String>? vehicleNumber,
    Expression<String>? notes,
    Expression<String>? createdByName,
    Expression<double>? total,
    Expression<bool>? priced,
    Expression<double>? pricedTotal,
    Expression<String>? pricedByName,
    Expression<DateTime>? pricedAt,
    Expression<bool>? verified,
    Expression<DateTime>? verifiedAt,
    Expression<String>? verifiedByName,
    Expression<String>? warehouseId,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (invoiceNumber != null) 'invoice_number': invoiceNumber,
      if (customerName != null) 'customer_name': customerName,
      if (driverName != null) 'driver_name': driverName,
      if (vehicleNumber != null) 'vehicle_number': vehicleNumber,
      if (notes != null) 'notes': notes,
      if (createdByName != null) 'created_by_name': createdByName,
      if (total != null) 'total': total,
      if (priced != null) 'priced': priced,
      if (pricedTotal != null) 'priced_total': pricedTotal,
      if (pricedByName != null) 'priced_by_name': pricedByName,
      if (pricedAt != null) 'priced_at': pricedAt,
      if (verified != null) 'verified': verified,
      if (verifiedAt != null) 'verified_at': verifiedAt,
      if (verifiedByName != null) 'verified_by_name': verifiedByName,
      if (warehouseId != null) 'warehouse_id': warehouseId,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InvoicesCompanion copyWith(
      {Value<String>? id,
      Value<String?>? invoiceNumber,
      Value<String>? customerName,
      Value<String?>? driverName,
      Value<String?>? vehicleNumber,
      Value<String?>? notes,
      Value<String?>? createdByName,
      Value<double>? total,
      Value<bool>? priced,
      Value<double?>? pricedTotal,
      Value<String?>? pricedByName,
      Value<DateTime?>? pricedAt,
      Value<bool>? verified,
      Value<DateTime?>? verifiedAt,
      Value<String?>? verifiedByName,
      Value<String?>? warehouseId,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return InvoicesCompanion(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      customerName: customerName ?? this.customerName,
      driverName: driverName ?? this.driverName,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      notes: notes ?? this.notes,
      createdByName: createdByName ?? this.createdByName,
      total: total ?? this.total,
      priced: priced ?? this.priced,
      pricedTotal: pricedTotal ?? this.pricedTotal,
      pricedByName: pricedByName ?? this.pricedByName,
      pricedAt: pricedAt ?? this.pricedAt,
      verified: verified ?? this.verified,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      verifiedByName: verifiedByName ?? this.verifiedByName,
      warehouseId: warehouseId ?? this.warehouseId,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (invoiceNumber.present) {
      map['invoice_number'] = Variable<String>(invoiceNumber.value);
    }
    if (customerName.present) {
      map['customer_name'] = Variable<String>(customerName.value);
    }
    if (driverName.present) {
      map['driver_name'] = Variable<String>(driverName.value);
    }
    if (vehicleNumber.present) {
      map['vehicle_number'] = Variable<String>(vehicleNumber.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (total.present) {
      map['total'] = Variable<double>(total.value);
    }
    if (priced.present) {
      map['priced'] = Variable<bool>(priced.value);
    }
    if (pricedTotal.present) {
      map['priced_total'] = Variable<double>(pricedTotal.value);
    }
    if (pricedByName.present) {
      map['priced_by_name'] = Variable<String>(pricedByName.value);
    }
    if (pricedAt.present) {
      map['priced_at'] = Variable<DateTime>(pricedAt.value);
    }
    if (verified.present) {
      map['verified'] = Variable<bool>(verified.value);
    }
    if (verifiedAt.present) {
      map['verified_at'] = Variable<DateTime>(verifiedAt.value);
    }
    if (verifiedByName.present) {
      map['verified_by_name'] = Variable<String>(verifiedByName.value);
    }
    if (warehouseId.present) {
      map['warehouse_id'] = Variable<String>(warehouseId.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InvoicesCompanion(')
          ..write('id: $id, ')
          ..write('invoiceNumber: $invoiceNumber, ')
          ..write('customerName: $customerName, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('createdByName: $createdByName, ')
          ..write('total: $total, ')
          ..write('priced: $priced, ')
          ..write('pricedTotal: $pricedTotal, ')
          ..write('pricedByName: $pricedByName, ')
          ..write('pricedAt: $pricedAt, ')
          ..write('verified: $verified, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('verifiedByName: $verifiedByName, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InvoiceItemsTable extends InvoiceItems
    with TableInfo<$InvoiceItemsTable, InvoiceItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InvoiceItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _invoiceIdMeta =
      const VerificationMeta('invoiceId');
  @override
  late final GeneratedColumn<String> invoiceId = GeneratedColumn<String>(
      'invoice_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _materialMeta =
      const VerificationMeta('material');
  @override
  late final GeneratedColumn<String> material = GeneratedColumn<String>(
      'material', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _materialSpecMeta =
      const VerificationMeta('materialSpec');
  @override
  late final GeneratedColumn<String> materialSpec = GeneratedColumn<String>(
      'material_spec', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<double> weight = GeneratedColumn<double>(
      'weight', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _quantityMeta =
      const VerificationMeta('quantity');
  @override
  late final GeneratedColumn<double> quantity = GeneratedColumn<double>(
      'quantity', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _unitPriceMeta =
      const VerificationMeta('unitPrice');
  @override
  late final GeneratedColumn<double> unitPrice = GeneratedColumn<double>(
      'unit_price', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _lineTotalMeta =
      const VerificationMeta('lineTotal');
  @override
  late final GeneratedColumn<double> lineTotal = GeneratedColumn<double>(
      'line_total', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        invoiceId,
        material,
        materialSpec,
        weight,
        quantity,
        unitPrice,
        lineTotal
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'invoice_items';
  @override
  VerificationContext validateIntegrity(Insertable<InvoiceItem> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('invoice_id')) {
      context.handle(_invoiceIdMeta,
          invoiceId.isAcceptableOrUnknown(data['invoice_id']!, _invoiceIdMeta));
    } else if (isInserting) {
      context.missing(_invoiceIdMeta);
    }
    if (data.containsKey('material')) {
      context.handle(_materialMeta,
          material.isAcceptableOrUnknown(data['material']!, _materialMeta));
    } else if (isInserting) {
      context.missing(_materialMeta);
    }
    if (data.containsKey('material_spec')) {
      context.handle(
          _materialSpecMeta,
          materialSpec.isAcceptableOrUnknown(
              data['material_spec']!, _materialSpecMeta));
    }
    if (data.containsKey('weight')) {
      context.handle(_weightMeta,
          weight.isAcceptableOrUnknown(data['weight']!, _weightMeta));
    }
    if (data.containsKey('quantity')) {
      context.handle(_quantityMeta,
          quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta));
    }
    if (data.containsKey('unit_price')) {
      context.handle(_unitPriceMeta,
          unitPrice.isAcceptableOrUnknown(data['unit_price']!, _unitPriceMeta));
    }
    if (data.containsKey('line_total')) {
      context.handle(_lineTotalMeta,
          lineTotal.isAcceptableOrUnknown(data['line_total']!, _lineTotalMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  InvoiceItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InvoiceItem(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      invoiceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}invoice_id'])!,
      material: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material'])!,
      materialSpec: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material_spec']),
      weight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}weight']),
      quantity: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}quantity']),
      unitPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}unit_price']),
      lineTotal: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}line_total']),
    );
  }

  @override
  $InvoiceItemsTable createAlias(String alias) {
    return $InvoiceItemsTable(attachedDatabase, alias);
  }
}

class InvoiceItem extends DataClass implements Insertable<InvoiceItem> {
  final String id;
  final String invoiceId;
  final String material;
  final String? materialSpec;
  final double? weight;
  final double? quantity;
  final double? unitPrice;
  final double? lineTotal;
  const InvoiceItem(
      {required this.id,
      required this.invoiceId,
      required this.material,
      this.materialSpec,
      this.weight,
      this.quantity,
      this.unitPrice,
      this.lineTotal});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['invoice_id'] = Variable<String>(invoiceId);
    map['material'] = Variable<String>(material);
    if (!nullToAbsent || materialSpec != null) {
      map['material_spec'] = Variable<String>(materialSpec);
    }
    if (!nullToAbsent || weight != null) {
      map['weight'] = Variable<double>(weight);
    }
    if (!nullToAbsent || quantity != null) {
      map['quantity'] = Variable<double>(quantity);
    }
    if (!nullToAbsent || unitPrice != null) {
      map['unit_price'] = Variable<double>(unitPrice);
    }
    if (!nullToAbsent || lineTotal != null) {
      map['line_total'] = Variable<double>(lineTotal);
    }
    return map;
  }

  InvoiceItemsCompanion toCompanion(bool nullToAbsent) {
    return InvoiceItemsCompanion(
      id: Value(id),
      invoiceId: Value(invoiceId),
      material: Value(material),
      materialSpec: materialSpec == null && nullToAbsent
          ? const Value.absent()
          : Value(materialSpec),
      weight:
          weight == null && nullToAbsent ? const Value.absent() : Value(weight),
      quantity: quantity == null && nullToAbsent
          ? const Value.absent()
          : Value(quantity),
      unitPrice: unitPrice == null && nullToAbsent
          ? const Value.absent()
          : Value(unitPrice),
      lineTotal: lineTotal == null && nullToAbsent
          ? const Value.absent()
          : Value(lineTotal),
    );
  }

  factory InvoiceItem.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InvoiceItem(
      id: serializer.fromJson<String>(json['id']),
      invoiceId: serializer.fromJson<String>(json['invoiceId']),
      material: serializer.fromJson<String>(json['material']),
      materialSpec: serializer.fromJson<String?>(json['materialSpec']),
      weight: serializer.fromJson<double?>(json['weight']),
      quantity: serializer.fromJson<double?>(json['quantity']),
      unitPrice: serializer.fromJson<double?>(json['unitPrice']),
      lineTotal: serializer.fromJson<double?>(json['lineTotal']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'invoiceId': serializer.toJson<String>(invoiceId),
      'material': serializer.toJson<String>(material),
      'materialSpec': serializer.toJson<String?>(materialSpec),
      'weight': serializer.toJson<double?>(weight),
      'quantity': serializer.toJson<double?>(quantity),
      'unitPrice': serializer.toJson<double?>(unitPrice),
      'lineTotal': serializer.toJson<double?>(lineTotal),
    };
  }

  InvoiceItem copyWith(
          {String? id,
          String? invoiceId,
          String? material,
          Value<String?> materialSpec = const Value.absent(),
          Value<double?> weight = const Value.absent(),
          Value<double?> quantity = const Value.absent(),
          Value<double?> unitPrice = const Value.absent(),
          Value<double?> lineTotal = const Value.absent()}) =>
      InvoiceItem(
        id: id ?? this.id,
        invoiceId: invoiceId ?? this.invoiceId,
        material: material ?? this.material,
        materialSpec:
            materialSpec.present ? materialSpec.value : this.materialSpec,
        weight: weight.present ? weight.value : this.weight,
        quantity: quantity.present ? quantity.value : this.quantity,
        unitPrice: unitPrice.present ? unitPrice.value : this.unitPrice,
        lineTotal: lineTotal.present ? lineTotal.value : this.lineTotal,
      );
  InvoiceItem copyWithCompanion(InvoiceItemsCompanion data) {
    return InvoiceItem(
      id: data.id.present ? data.id.value : this.id,
      invoiceId: data.invoiceId.present ? data.invoiceId.value : this.invoiceId,
      material: data.material.present ? data.material.value : this.material,
      materialSpec: data.materialSpec.present
          ? data.materialSpec.value
          : this.materialSpec,
      weight: data.weight.present ? data.weight.value : this.weight,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      unitPrice: data.unitPrice.present ? data.unitPrice.value : this.unitPrice,
      lineTotal: data.lineTotal.present ? data.lineTotal.value : this.lineTotal,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InvoiceItem(')
          ..write('id: $id, ')
          ..write('invoiceId: $invoiceId, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('weight: $weight, ')
          ..write('quantity: $quantity, ')
          ..write('unitPrice: $unitPrice, ')
          ..write('lineTotal: $lineTotal')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, invoiceId, material, materialSpec, weight,
      quantity, unitPrice, lineTotal);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InvoiceItem &&
          other.id == this.id &&
          other.invoiceId == this.invoiceId &&
          other.material == this.material &&
          other.materialSpec == this.materialSpec &&
          other.weight == this.weight &&
          other.quantity == this.quantity &&
          other.unitPrice == this.unitPrice &&
          other.lineTotal == this.lineTotal);
}

class InvoiceItemsCompanion extends UpdateCompanion<InvoiceItem> {
  final Value<String> id;
  final Value<String> invoiceId;
  final Value<String> material;
  final Value<String?> materialSpec;
  final Value<double?> weight;
  final Value<double?> quantity;
  final Value<double?> unitPrice;
  final Value<double?> lineTotal;
  final Value<int> rowid;
  const InvoiceItemsCompanion({
    this.id = const Value.absent(),
    this.invoiceId = const Value.absent(),
    this.material = const Value.absent(),
    this.materialSpec = const Value.absent(),
    this.weight = const Value.absent(),
    this.quantity = const Value.absent(),
    this.unitPrice = const Value.absent(),
    this.lineTotal = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InvoiceItemsCompanion.insert({
    required String id,
    required String invoiceId,
    required String material,
    this.materialSpec = const Value.absent(),
    this.weight = const Value.absent(),
    this.quantity = const Value.absent(),
    this.unitPrice = const Value.absent(),
    this.lineTotal = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        invoiceId = Value(invoiceId),
        material = Value(material);
  static Insertable<InvoiceItem> custom({
    Expression<String>? id,
    Expression<String>? invoiceId,
    Expression<String>? material,
    Expression<String>? materialSpec,
    Expression<double>? weight,
    Expression<double>? quantity,
    Expression<double>? unitPrice,
    Expression<double>? lineTotal,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (invoiceId != null) 'invoice_id': invoiceId,
      if (material != null) 'material': material,
      if (materialSpec != null) 'material_spec': materialSpec,
      if (weight != null) 'weight': weight,
      if (quantity != null) 'quantity': quantity,
      if (unitPrice != null) 'unit_price': unitPrice,
      if (lineTotal != null) 'line_total': lineTotal,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InvoiceItemsCompanion copyWith(
      {Value<String>? id,
      Value<String>? invoiceId,
      Value<String>? material,
      Value<String?>? materialSpec,
      Value<double?>? weight,
      Value<double?>? quantity,
      Value<double?>? unitPrice,
      Value<double?>? lineTotal,
      Value<int>? rowid}) {
    return InvoiceItemsCompanion(
      id: id ?? this.id,
      invoiceId: invoiceId ?? this.invoiceId,
      material: material ?? this.material,
      materialSpec: materialSpec ?? this.materialSpec,
      weight: weight ?? this.weight,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      lineTotal: lineTotal ?? this.lineTotal,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (invoiceId.present) {
      map['invoice_id'] = Variable<String>(invoiceId.value);
    }
    if (material.present) {
      map['material'] = Variable<String>(material.value);
    }
    if (materialSpec.present) {
      map['material_spec'] = Variable<String>(materialSpec.value);
    }
    if (weight.present) {
      map['weight'] = Variable<double>(weight.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<double>(quantity.value);
    }
    if (unitPrice.present) {
      map['unit_price'] = Variable<double>(unitPrice.value);
    }
    if (lineTotal.present) {
      map['line_total'] = Variable<double>(lineTotal.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InvoiceItemsCompanion(')
          ..write('id: $id, ')
          ..write('invoiceId: $invoiceId, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('weight: $weight, ')
          ..write('quantity: $quantity, ')
          ..write('unitPrice: $unitPrice, ')
          ..write('lineTotal: $lineTotal, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImportAttachmentBatchesTable extends ImportAttachmentBatches
    with TableInfo<$ImportAttachmentBatchesTable, ImportAttachmentBatche> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImportAttachmentBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _batchCodeMeta =
      const VerificationMeta('batchCode');
  @override
  late final GeneratedColumn<String> batchCode = GeneratedColumn<String>(
      'batch_code', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _warehouseIdMeta =
      const VerificationMeta('warehouseId');
  @override
  late final GeneratedColumn<String> warehouseId = GeneratedColumn<String>(
      'warehouse_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _movementIdsJsonMeta =
      const VerificationMeta('movementIdsJson');
  @override
  late final GeneratedColumn<String> movementIdsJson = GeneratedColumn<String>(
      'movement_ids_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _totalWeightMeta =
      const VerificationMeta('totalWeight');
  @override
  late final GeneratedColumn<double> totalWeight = GeneratedColumn<double>(
      'total_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _driverNameMeta =
      const VerificationMeta('driverName');
  @override
  late final GeneratedColumn<String> driverName = GeneratedColumn<String>(
      'driver_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _vehicleNumberMeta =
      const VerificationMeta('vehicleNumber');
  @override
  late final GeneratedColumn<String> vehicleNumber = GeneratedColumn<String>(
      'vehicle_number', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _localImagePathsJsonMeta =
      const VerificationMeta('localImagePathsJson');
  @override
  late final GeneratedColumn<String> localImagePathsJson =
      GeneratedColumn<String>('local_image_paths_json', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant('[]'));
  static const VerificationMeta _remoteImagesJsonMeta =
      const VerificationMeta('remoteImagesJson');
  @override
  late final GeneratedColumn<String> remoteImagesJson = GeneratedColumn<String>(
      'remote_images_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _createdByNameMeta =
      const VerificationMeta('createdByName');
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
      'created_by_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _reviewedByNameMeta =
      const VerificationMeta('reviewedByName');
  @override
  late final GeneratedColumn<String> reviewedByName = GeneratedColumn<String>(
      'reviewed_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _reviewedMeta =
      const VerificationMeta('reviewed');
  @override
  late final GeneratedColumn<bool> reviewed = GeneratedColumn<bool>(
      'reviewed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("reviewed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        batchCode,
        warehouseId,
        movementIdsJson,
        totalWeight,
        driverName,
        vehicleNumber,
        notes,
        localImagePathsJson,
        remoteImagesJson,
        createdByName,
        reviewedByName,
        reviewed,
        syncStatus,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'import_attachment_batches';
  @override
  VerificationContext validateIntegrity(
      Insertable<ImportAttachmentBatche> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('batch_code')) {
      context.handle(_batchCodeMeta,
          batchCode.isAcceptableOrUnknown(data['batch_code']!, _batchCodeMeta));
    }
    if (data.containsKey('warehouse_id')) {
      context.handle(
          _warehouseIdMeta,
          warehouseId.isAcceptableOrUnknown(
              data['warehouse_id']!, _warehouseIdMeta));
    } else if (isInserting) {
      context.missing(_warehouseIdMeta);
    }
    if (data.containsKey('movement_ids_json')) {
      context.handle(
          _movementIdsJsonMeta,
          movementIdsJson.isAcceptableOrUnknown(
              data['movement_ids_json']!, _movementIdsJsonMeta));
    } else if (isInserting) {
      context.missing(_movementIdsJsonMeta);
    }
    if (data.containsKey('total_weight')) {
      context.handle(
          _totalWeightMeta,
          totalWeight.isAcceptableOrUnknown(
              data['total_weight']!, _totalWeightMeta));
    }
    if (data.containsKey('driver_name')) {
      context.handle(
          _driverNameMeta,
          driverName.isAcceptableOrUnknown(
              data['driver_name']!, _driverNameMeta));
    }
    if (data.containsKey('vehicle_number')) {
      context.handle(
          _vehicleNumberMeta,
          vehicleNumber.isAcceptableOrUnknown(
              data['vehicle_number']!, _vehicleNumberMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('local_image_paths_json')) {
      context.handle(
          _localImagePathsJsonMeta,
          localImagePathsJson.isAcceptableOrUnknown(
              data['local_image_paths_json']!, _localImagePathsJsonMeta));
    }
    if (data.containsKey('remote_images_json')) {
      context.handle(
          _remoteImagesJsonMeta,
          remoteImagesJson.isAcceptableOrUnknown(
              data['remote_images_json']!, _remoteImagesJsonMeta));
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
          _createdByNameMeta,
          createdByName.isAcceptableOrUnknown(
              data['created_by_name']!, _createdByNameMeta));
    }
    if (data.containsKey('reviewed_by_name')) {
      context.handle(
          _reviewedByNameMeta,
          reviewedByName.isAcceptableOrUnknown(
              data['reviewed_by_name']!, _reviewedByNameMeta));
    }
    if (data.containsKey('reviewed')) {
      context.handle(_reviewedMeta,
          reviewed.isAcceptableOrUnknown(data['reviewed']!, _reviewedMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportAttachmentBatche map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportAttachmentBatche(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      batchCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}batch_code']),
      warehouseId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warehouse_id'])!,
      movementIdsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}movement_ids_json'])!,
      totalWeight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}total_weight'])!,
      driverName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}driver_name'])!,
      vehicleNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_number'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      localImagePathsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}local_image_paths_json'])!,
      remoteImagesJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}remote_images_json'])!,
      createdByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}created_by_name'])!,
      reviewedByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}reviewed_by_name']),
      reviewed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}reviewed'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $ImportAttachmentBatchesTable createAlias(String alias) {
    return $ImportAttachmentBatchesTable(attachedDatabase, alias);
  }
}

class ImportAttachmentBatche extends DataClass
    implements Insertable<ImportAttachmentBatche> {
  final String id;
  final String? batchCode;
  final String warehouseId;
  final String movementIdsJson;
  final double totalWeight;
  final String driverName;
  final String vehicleNumber;
  final String notes;
  final String localImagePathsJson;
  final String remoteImagesJson;
  final String createdByName;
  final String? reviewedByName;
  final bool reviewed;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  const ImportAttachmentBatche(
      {required this.id,
      this.batchCode,
      required this.warehouseId,
      required this.movementIdsJson,
      required this.totalWeight,
      required this.driverName,
      required this.vehicleNumber,
      required this.notes,
      required this.localImagePathsJson,
      required this.remoteImagesJson,
      required this.createdByName,
      this.reviewedByName,
      required this.reviewed,
      required this.syncStatus,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || batchCode != null) {
      map['batch_code'] = Variable<String>(batchCode);
    }
    map['warehouse_id'] = Variable<String>(warehouseId);
    map['movement_ids_json'] = Variable<String>(movementIdsJson);
    map['total_weight'] = Variable<double>(totalWeight);
    map['driver_name'] = Variable<String>(driverName);
    map['vehicle_number'] = Variable<String>(vehicleNumber);
    map['notes'] = Variable<String>(notes);
    map['local_image_paths_json'] = Variable<String>(localImagePathsJson);
    map['remote_images_json'] = Variable<String>(remoteImagesJson);
    map['created_by_name'] = Variable<String>(createdByName);
    if (!nullToAbsent || reviewedByName != null) {
      map['reviewed_by_name'] = Variable<String>(reviewedByName);
    }
    map['reviewed'] = Variable<bool>(reviewed);
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ImportAttachmentBatchesCompanion toCompanion(bool nullToAbsent) {
    return ImportAttachmentBatchesCompanion(
      id: Value(id),
      batchCode: batchCode == null && nullToAbsent
          ? const Value.absent()
          : Value(batchCode),
      warehouseId: Value(warehouseId),
      movementIdsJson: Value(movementIdsJson),
      totalWeight: Value(totalWeight),
      driverName: Value(driverName),
      vehicleNumber: Value(vehicleNumber),
      notes: Value(notes),
      localImagePathsJson: Value(localImagePathsJson),
      remoteImagesJson: Value(remoteImagesJson),
      createdByName: Value(createdByName),
      reviewedByName: reviewedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewedByName),
      reviewed: Value(reviewed),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ImportAttachmentBatche.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportAttachmentBatche(
      id: serializer.fromJson<String>(json['id']),
      batchCode: serializer.fromJson<String?>(json['batchCode']),
      warehouseId: serializer.fromJson<String>(json['warehouseId']),
      movementIdsJson: serializer.fromJson<String>(json['movementIdsJson']),
      totalWeight: serializer.fromJson<double>(json['totalWeight']),
      driverName: serializer.fromJson<String>(json['driverName']),
      vehicleNumber: serializer.fromJson<String>(json['vehicleNumber']),
      notes: serializer.fromJson<String>(json['notes']),
      localImagePathsJson:
          serializer.fromJson<String>(json['localImagePathsJson']),
      remoteImagesJson: serializer.fromJson<String>(json['remoteImagesJson']),
      createdByName: serializer.fromJson<String>(json['createdByName']),
      reviewedByName: serializer.fromJson<String?>(json['reviewedByName']),
      reviewed: serializer.fromJson<bool>(json['reviewed']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'batchCode': serializer.toJson<String?>(batchCode),
      'warehouseId': serializer.toJson<String>(warehouseId),
      'movementIdsJson': serializer.toJson<String>(movementIdsJson),
      'totalWeight': serializer.toJson<double>(totalWeight),
      'driverName': serializer.toJson<String>(driverName),
      'vehicleNumber': serializer.toJson<String>(vehicleNumber),
      'notes': serializer.toJson<String>(notes),
      'localImagePathsJson': serializer.toJson<String>(localImagePathsJson),
      'remoteImagesJson': serializer.toJson<String>(remoteImagesJson),
      'createdByName': serializer.toJson<String>(createdByName),
      'reviewedByName': serializer.toJson<String?>(reviewedByName),
      'reviewed': serializer.toJson<bool>(reviewed),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ImportAttachmentBatche copyWith(
          {String? id,
          Value<String?> batchCode = const Value.absent(),
          String? warehouseId,
          String? movementIdsJson,
          double? totalWeight,
          String? driverName,
          String? vehicleNumber,
          String? notes,
          String? localImagePathsJson,
          String? remoteImagesJson,
          String? createdByName,
          Value<String?> reviewedByName = const Value.absent(),
          bool? reviewed,
          String? syncStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      ImportAttachmentBatche(
        id: id ?? this.id,
        batchCode: batchCode.present ? batchCode.value : this.batchCode,
        warehouseId: warehouseId ?? this.warehouseId,
        movementIdsJson: movementIdsJson ?? this.movementIdsJson,
        totalWeight: totalWeight ?? this.totalWeight,
        driverName: driverName ?? this.driverName,
        vehicleNumber: vehicleNumber ?? this.vehicleNumber,
        notes: notes ?? this.notes,
        localImagePathsJson: localImagePathsJson ?? this.localImagePathsJson,
        remoteImagesJson: remoteImagesJson ?? this.remoteImagesJson,
        createdByName: createdByName ?? this.createdByName,
        reviewedByName:
            reviewedByName.present ? reviewedByName.value : this.reviewedByName,
        reviewed: reviewed ?? this.reviewed,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  ImportAttachmentBatche copyWithCompanion(
      ImportAttachmentBatchesCompanion data) {
    return ImportAttachmentBatche(
      id: data.id.present ? data.id.value : this.id,
      batchCode: data.batchCode.present ? data.batchCode.value : this.batchCode,
      warehouseId:
          data.warehouseId.present ? data.warehouseId.value : this.warehouseId,
      movementIdsJson: data.movementIdsJson.present
          ? data.movementIdsJson.value
          : this.movementIdsJson,
      totalWeight:
          data.totalWeight.present ? data.totalWeight.value : this.totalWeight,
      driverName:
          data.driverName.present ? data.driverName.value : this.driverName,
      vehicleNumber: data.vehicleNumber.present
          ? data.vehicleNumber.value
          : this.vehicleNumber,
      notes: data.notes.present ? data.notes.value : this.notes,
      localImagePathsJson: data.localImagePathsJson.present
          ? data.localImagePathsJson.value
          : this.localImagePathsJson,
      remoteImagesJson: data.remoteImagesJson.present
          ? data.remoteImagesJson.value
          : this.remoteImagesJson,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      reviewedByName: data.reviewedByName.present
          ? data.reviewedByName.value
          : this.reviewedByName,
      reviewed: data.reviewed.present ? data.reviewed.value : this.reviewed,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportAttachmentBatche(')
          ..write('id: $id, ')
          ..write('batchCode: $batchCode, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('movementIdsJson: $movementIdsJson, ')
          ..write('totalWeight: $totalWeight, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('localImagePathsJson: $localImagePathsJson, ')
          ..write('remoteImagesJson: $remoteImagesJson, ')
          ..write('createdByName: $createdByName, ')
          ..write('reviewedByName: $reviewedByName, ')
          ..write('reviewed: $reviewed, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      batchCode,
      warehouseId,
      movementIdsJson,
      totalWeight,
      driverName,
      vehicleNumber,
      notes,
      localImagePathsJson,
      remoteImagesJson,
      createdByName,
      reviewedByName,
      reviewed,
      syncStatus,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportAttachmentBatche &&
          other.id == this.id &&
          other.batchCode == this.batchCode &&
          other.warehouseId == this.warehouseId &&
          other.movementIdsJson == this.movementIdsJson &&
          other.totalWeight == this.totalWeight &&
          other.driverName == this.driverName &&
          other.vehicleNumber == this.vehicleNumber &&
          other.notes == this.notes &&
          other.localImagePathsJson == this.localImagePathsJson &&
          other.remoteImagesJson == this.remoteImagesJson &&
          other.createdByName == this.createdByName &&
          other.reviewedByName == this.reviewedByName &&
          other.reviewed == this.reviewed &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ImportAttachmentBatchesCompanion
    extends UpdateCompanion<ImportAttachmentBatche> {
  final Value<String> id;
  final Value<String?> batchCode;
  final Value<String> warehouseId;
  final Value<String> movementIdsJson;
  final Value<double> totalWeight;
  final Value<String> driverName;
  final Value<String> vehicleNumber;
  final Value<String> notes;
  final Value<String> localImagePathsJson;
  final Value<String> remoteImagesJson;
  final Value<String> createdByName;
  final Value<String?> reviewedByName;
  final Value<bool> reviewed;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ImportAttachmentBatchesCompanion({
    this.id = const Value.absent(),
    this.batchCode = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.movementIdsJson = const Value.absent(),
    this.totalWeight = const Value.absent(),
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.localImagePathsJson = const Value.absent(),
    this.remoteImagesJson = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.reviewedByName = const Value.absent(),
    this.reviewed = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImportAttachmentBatchesCompanion.insert({
    required String id,
    this.batchCode = const Value.absent(),
    required String warehouseId,
    required String movementIdsJson,
    this.totalWeight = const Value.absent(),
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.localImagePathsJson = const Value.absent(),
    this.remoteImagesJson = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.reviewedByName = const Value.absent(),
    this.reviewed = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        warehouseId = Value(warehouseId),
        movementIdsJson = Value(movementIdsJson);
  static Insertable<ImportAttachmentBatche> custom({
    Expression<String>? id,
    Expression<String>? batchCode,
    Expression<String>? warehouseId,
    Expression<String>? movementIdsJson,
    Expression<double>? totalWeight,
    Expression<String>? driverName,
    Expression<String>? vehicleNumber,
    Expression<String>? notes,
    Expression<String>? localImagePathsJson,
    Expression<String>? remoteImagesJson,
    Expression<String>? createdByName,
    Expression<String>? reviewedByName,
    Expression<bool>? reviewed,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (batchCode != null) 'batch_code': batchCode,
      if (warehouseId != null) 'warehouse_id': warehouseId,
      if (movementIdsJson != null) 'movement_ids_json': movementIdsJson,
      if (totalWeight != null) 'total_weight': totalWeight,
      if (driverName != null) 'driver_name': driverName,
      if (vehicleNumber != null) 'vehicle_number': vehicleNumber,
      if (notes != null) 'notes': notes,
      if (localImagePathsJson != null)
        'local_image_paths_json': localImagePathsJson,
      if (remoteImagesJson != null) 'remote_images_json': remoteImagesJson,
      if (createdByName != null) 'created_by_name': createdByName,
      if (reviewedByName != null) 'reviewed_by_name': reviewedByName,
      if (reviewed != null) 'reviewed': reviewed,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImportAttachmentBatchesCompanion copyWith(
      {Value<String>? id,
      Value<String?>? batchCode,
      Value<String>? warehouseId,
      Value<String>? movementIdsJson,
      Value<double>? totalWeight,
      Value<String>? driverName,
      Value<String>? vehicleNumber,
      Value<String>? notes,
      Value<String>? localImagePathsJson,
      Value<String>? remoteImagesJson,
      Value<String>? createdByName,
      Value<String?>? reviewedByName,
      Value<bool>? reviewed,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return ImportAttachmentBatchesCompanion(
      id: id ?? this.id,
      batchCode: batchCode ?? this.batchCode,
      warehouseId: warehouseId ?? this.warehouseId,
      movementIdsJson: movementIdsJson ?? this.movementIdsJson,
      totalWeight: totalWeight ?? this.totalWeight,
      driverName: driverName ?? this.driverName,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      notes: notes ?? this.notes,
      localImagePathsJson: localImagePathsJson ?? this.localImagePathsJson,
      remoteImagesJson: remoteImagesJson ?? this.remoteImagesJson,
      createdByName: createdByName ?? this.createdByName,
      reviewedByName: reviewedByName ?? this.reviewedByName,
      reviewed: reviewed ?? this.reviewed,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (batchCode.present) {
      map['batch_code'] = Variable<String>(batchCode.value);
    }
    if (warehouseId.present) {
      map['warehouse_id'] = Variable<String>(warehouseId.value);
    }
    if (movementIdsJson.present) {
      map['movement_ids_json'] = Variable<String>(movementIdsJson.value);
    }
    if (totalWeight.present) {
      map['total_weight'] = Variable<double>(totalWeight.value);
    }
    if (driverName.present) {
      map['driver_name'] = Variable<String>(driverName.value);
    }
    if (vehicleNumber.present) {
      map['vehicle_number'] = Variable<String>(vehicleNumber.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (localImagePathsJson.present) {
      map['local_image_paths_json'] =
          Variable<String>(localImagePathsJson.value);
    }
    if (remoteImagesJson.present) {
      map['remote_images_json'] = Variable<String>(remoteImagesJson.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (reviewedByName.present) {
      map['reviewed_by_name'] = Variable<String>(reviewedByName.value);
    }
    if (reviewed.present) {
      map['reviewed'] = Variable<bool>(reviewed.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImportAttachmentBatchesCompanion(')
          ..write('id: $id, ')
          ..write('batchCode: $batchCode, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('movementIdsJson: $movementIdsJson, ')
          ..write('totalWeight: $totalWeight, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('localImagePathsJson: $localImagePathsJson, ')
          ..write('remoteImagesJson: $remoteImagesJson, ')
          ..write('createdByName: $createdByName, ')
          ..write('reviewedByName: $reviewedByName, ')
          ..write('reviewed: $reviewed, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WarehouseTransfersTable extends WarehouseTransfers
    with TableInfo<$WarehouseTransfersTable, WarehouseTransfer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WarehouseTransfersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _transferCodeMeta =
      const VerificationMeta('transferCode');
  @override
  late final GeneratedColumn<String> transferCode = GeneratedColumn<String>(
      'transfer_code', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sourceWarehouseIdMeta =
      const VerificationMeta('sourceWarehouseId');
  @override
  late final GeneratedColumn<String> sourceWarehouseId =
      GeneratedColumn<String>('source_warehouse_id', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _destinationWarehouseIdMeta =
      const VerificationMeta('destinationWarehouseId');
  @override
  late final GeneratedColumn<String> destinationWarehouseId =
      GeneratedColumn<String>('destination_warehouse_id', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _itemsJsonMeta =
      const VerificationMeta('itemsJson');
  @override
  late final GeneratedColumn<String> itemsJson = GeneratedColumn<String>(
      'items_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _totalWeightMeta =
      const VerificationMeta('totalWeight');
  @override
  late final GeneratedColumn<double> totalWeight = GeneratedColumn<double>(
      'total_weight', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _driverNameMeta =
      const VerificationMeta('driverName');
  @override
  late final GeneratedColumn<String> driverName = GeneratedColumn<String>(
      'driver_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _vehicleNumberMeta =
      const VerificationMeta('vehicleNumber');
  @override
  late final GeneratedColumn<String> vehicleNumber = GeneratedColumn<String>(
      'vehicle_number', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        transferCode,
        sourceWarehouseId,
        destinationWarehouseId,
        status,
        itemsJson,
        totalWeight,
        driverName,
        vehicleNumber,
        notes,
        syncStatus,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'warehouse_transfers';
  @override
  VerificationContext validateIntegrity(Insertable<WarehouseTransfer> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('transfer_code')) {
      context.handle(
          _transferCodeMeta,
          transferCode.isAcceptableOrUnknown(
              data['transfer_code']!, _transferCodeMeta));
    }
    if (data.containsKey('source_warehouse_id')) {
      context.handle(
          _sourceWarehouseIdMeta,
          sourceWarehouseId.isAcceptableOrUnknown(
              data['source_warehouse_id']!, _sourceWarehouseIdMeta));
    } else if (isInserting) {
      context.missing(_sourceWarehouseIdMeta);
    }
    if (data.containsKey('destination_warehouse_id')) {
      context.handle(
          _destinationWarehouseIdMeta,
          destinationWarehouseId.isAcceptableOrUnknown(
              data['destination_warehouse_id']!, _destinationWarehouseIdMeta));
    } else if (isInserting) {
      context.missing(_destinationWarehouseIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('items_json')) {
      context.handle(_itemsJsonMeta,
          itemsJson.isAcceptableOrUnknown(data['items_json']!, _itemsJsonMeta));
    } else if (isInserting) {
      context.missing(_itemsJsonMeta);
    }
    if (data.containsKey('total_weight')) {
      context.handle(
          _totalWeightMeta,
          totalWeight.isAcceptableOrUnknown(
              data['total_weight']!, _totalWeightMeta));
    } else if (isInserting) {
      context.missing(_totalWeightMeta);
    }
    if (data.containsKey('driver_name')) {
      context.handle(
          _driverNameMeta,
          driverName.isAcceptableOrUnknown(
              data['driver_name']!, _driverNameMeta));
    }
    if (data.containsKey('vehicle_number')) {
      context.handle(
          _vehicleNumberMeta,
          vehicleNumber.isAcceptableOrUnknown(
              data['vehicle_number']!, _vehicleNumberMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WarehouseTransfer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WarehouseTransfer(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      transferCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}transfer_code']),
      sourceWarehouseId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}source_warehouse_id'])!,
      destinationWarehouseId: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}destination_warehouse_id'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      itemsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}items_json'])!,
      totalWeight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}total_weight'])!,
      driverName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}driver_name'])!,
      vehicleNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_number'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $WarehouseTransfersTable createAlias(String alias) {
    return $WarehouseTransfersTable(attachedDatabase, alias);
  }
}

class WarehouseTransfer extends DataClass
    implements Insertable<WarehouseTransfer> {
  final String id;
  final String? transferCode;
  final String sourceWarehouseId;
  final String destinationWarehouseId;
  final String status;
  final String itemsJson;
  final double totalWeight;
  final String driverName;
  final String vehicleNumber;
  final String notes;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  const WarehouseTransfer(
      {required this.id,
      this.transferCode,
      required this.sourceWarehouseId,
      required this.destinationWarehouseId,
      required this.status,
      required this.itemsJson,
      required this.totalWeight,
      required this.driverName,
      required this.vehicleNumber,
      required this.notes,
      required this.syncStatus,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || transferCode != null) {
      map['transfer_code'] = Variable<String>(transferCode);
    }
    map['source_warehouse_id'] = Variable<String>(sourceWarehouseId);
    map['destination_warehouse_id'] = Variable<String>(destinationWarehouseId);
    map['status'] = Variable<String>(status);
    map['items_json'] = Variable<String>(itemsJson);
    map['total_weight'] = Variable<double>(totalWeight);
    map['driver_name'] = Variable<String>(driverName);
    map['vehicle_number'] = Variable<String>(vehicleNumber);
    map['notes'] = Variable<String>(notes);
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  WarehouseTransfersCompanion toCompanion(bool nullToAbsent) {
    return WarehouseTransfersCompanion(
      id: Value(id),
      transferCode: transferCode == null && nullToAbsent
          ? const Value.absent()
          : Value(transferCode),
      sourceWarehouseId: Value(sourceWarehouseId),
      destinationWarehouseId: Value(destinationWarehouseId),
      status: Value(status),
      itemsJson: Value(itemsJson),
      totalWeight: Value(totalWeight),
      driverName: Value(driverName),
      vehicleNumber: Value(vehicleNumber),
      notes: Value(notes),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory WarehouseTransfer.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WarehouseTransfer(
      id: serializer.fromJson<String>(json['id']),
      transferCode: serializer.fromJson<String?>(json['transferCode']),
      sourceWarehouseId: serializer.fromJson<String>(json['sourceWarehouseId']),
      destinationWarehouseId:
          serializer.fromJson<String>(json['destinationWarehouseId']),
      status: serializer.fromJson<String>(json['status']),
      itemsJson: serializer.fromJson<String>(json['itemsJson']),
      totalWeight: serializer.fromJson<double>(json['totalWeight']),
      driverName: serializer.fromJson<String>(json['driverName']),
      vehicleNumber: serializer.fromJson<String>(json['vehicleNumber']),
      notes: serializer.fromJson<String>(json['notes']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'transferCode': serializer.toJson<String?>(transferCode),
      'sourceWarehouseId': serializer.toJson<String>(sourceWarehouseId),
      'destinationWarehouseId':
          serializer.toJson<String>(destinationWarehouseId),
      'status': serializer.toJson<String>(status),
      'itemsJson': serializer.toJson<String>(itemsJson),
      'totalWeight': serializer.toJson<double>(totalWeight),
      'driverName': serializer.toJson<String>(driverName),
      'vehicleNumber': serializer.toJson<String>(vehicleNumber),
      'notes': serializer.toJson<String>(notes),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  WarehouseTransfer copyWith(
          {String? id,
          Value<String?> transferCode = const Value.absent(),
          String? sourceWarehouseId,
          String? destinationWarehouseId,
          String? status,
          String? itemsJson,
          double? totalWeight,
          String? driverName,
          String? vehicleNumber,
          String? notes,
          String? syncStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      WarehouseTransfer(
        id: id ?? this.id,
        transferCode:
            transferCode.present ? transferCode.value : this.transferCode,
        sourceWarehouseId: sourceWarehouseId ?? this.sourceWarehouseId,
        destinationWarehouseId:
            destinationWarehouseId ?? this.destinationWarehouseId,
        status: status ?? this.status,
        itemsJson: itemsJson ?? this.itemsJson,
        totalWeight: totalWeight ?? this.totalWeight,
        driverName: driverName ?? this.driverName,
        vehicleNumber: vehicleNumber ?? this.vehicleNumber,
        notes: notes ?? this.notes,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  WarehouseTransfer copyWithCompanion(WarehouseTransfersCompanion data) {
    return WarehouseTransfer(
      id: data.id.present ? data.id.value : this.id,
      transferCode: data.transferCode.present
          ? data.transferCode.value
          : this.transferCode,
      sourceWarehouseId: data.sourceWarehouseId.present
          ? data.sourceWarehouseId.value
          : this.sourceWarehouseId,
      destinationWarehouseId: data.destinationWarehouseId.present
          ? data.destinationWarehouseId.value
          : this.destinationWarehouseId,
      status: data.status.present ? data.status.value : this.status,
      itemsJson: data.itemsJson.present ? data.itemsJson.value : this.itemsJson,
      totalWeight:
          data.totalWeight.present ? data.totalWeight.value : this.totalWeight,
      driverName:
          data.driverName.present ? data.driverName.value : this.driverName,
      vehicleNumber: data.vehicleNumber.present
          ? data.vehicleNumber.value
          : this.vehicleNumber,
      notes: data.notes.present ? data.notes.value : this.notes,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WarehouseTransfer(')
          ..write('id: $id, ')
          ..write('transferCode: $transferCode, ')
          ..write('sourceWarehouseId: $sourceWarehouseId, ')
          ..write('destinationWarehouseId: $destinationWarehouseId, ')
          ..write('status: $status, ')
          ..write('itemsJson: $itemsJson, ')
          ..write('totalWeight: $totalWeight, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      transferCode,
      sourceWarehouseId,
      destinationWarehouseId,
      status,
      itemsJson,
      totalWeight,
      driverName,
      vehicleNumber,
      notes,
      syncStatus,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WarehouseTransfer &&
          other.id == this.id &&
          other.transferCode == this.transferCode &&
          other.sourceWarehouseId == this.sourceWarehouseId &&
          other.destinationWarehouseId == this.destinationWarehouseId &&
          other.status == this.status &&
          other.itemsJson == this.itemsJson &&
          other.totalWeight == this.totalWeight &&
          other.driverName == this.driverName &&
          other.vehicleNumber == this.vehicleNumber &&
          other.notes == this.notes &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class WarehouseTransfersCompanion extends UpdateCompanion<WarehouseTransfer> {
  final Value<String> id;
  final Value<String?> transferCode;
  final Value<String> sourceWarehouseId;
  final Value<String> destinationWarehouseId;
  final Value<String> status;
  final Value<String> itemsJson;
  final Value<double> totalWeight;
  final Value<String> driverName;
  final Value<String> vehicleNumber;
  final Value<String> notes;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const WarehouseTransfersCompanion({
    this.id = const Value.absent(),
    this.transferCode = const Value.absent(),
    this.sourceWarehouseId = const Value.absent(),
    this.destinationWarehouseId = const Value.absent(),
    this.status = const Value.absent(),
    this.itemsJson = const Value.absent(),
    this.totalWeight = const Value.absent(),
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WarehouseTransfersCompanion.insert({
    required String id,
    this.transferCode = const Value.absent(),
    required String sourceWarehouseId,
    required String destinationWarehouseId,
    this.status = const Value.absent(),
    required String itemsJson,
    required double totalWeight,
    this.driverName = const Value.absent(),
    this.vehicleNumber = const Value.absent(),
    this.notes = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        sourceWarehouseId = Value(sourceWarehouseId),
        destinationWarehouseId = Value(destinationWarehouseId),
        itemsJson = Value(itemsJson),
        totalWeight = Value(totalWeight);
  static Insertable<WarehouseTransfer> custom({
    Expression<String>? id,
    Expression<String>? transferCode,
    Expression<String>? sourceWarehouseId,
    Expression<String>? destinationWarehouseId,
    Expression<String>? status,
    Expression<String>? itemsJson,
    Expression<double>? totalWeight,
    Expression<String>? driverName,
    Expression<String>? vehicleNumber,
    Expression<String>? notes,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (transferCode != null) 'transfer_code': transferCode,
      if (sourceWarehouseId != null) 'source_warehouse_id': sourceWarehouseId,
      if (destinationWarehouseId != null)
        'destination_warehouse_id': destinationWarehouseId,
      if (status != null) 'status': status,
      if (itemsJson != null) 'items_json': itemsJson,
      if (totalWeight != null) 'total_weight': totalWeight,
      if (driverName != null) 'driver_name': driverName,
      if (vehicleNumber != null) 'vehicle_number': vehicleNumber,
      if (notes != null) 'notes': notes,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WarehouseTransfersCompanion copyWith(
      {Value<String>? id,
      Value<String?>? transferCode,
      Value<String>? sourceWarehouseId,
      Value<String>? destinationWarehouseId,
      Value<String>? status,
      Value<String>? itemsJson,
      Value<double>? totalWeight,
      Value<String>? driverName,
      Value<String>? vehicleNumber,
      Value<String>? notes,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return WarehouseTransfersCompanion(
      id: id ?? this.id,
      transferCode: transferCode ?? this.transferCode,
      sourceWarehouseId: sourceWarehouseId ?? this.sourceWarehouseId,
      destinationWarehouseId:
          destinationWarehouseId ?? this.destinationWarehouseId,
      status: status ?? this.status,
      itemsJson: itemsJson ?? this.itemsJson,
      totalWeight: totalWeight ?? this.totalWeight,
      driverName: driverName ?? this.driverName,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      notes: notes ?? this.notes,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (transferCode.present) {
      map['transfer_code'] = Variable<String>(transferCode.value);
    }
    if (sourceWarehouseId.present) {
      map['source_warehouse_id'] = Variable<String>(sourceWarehouseId.value);
    }
    if (destinationWarehouseId.present) {
      map['destination_warehouse_id'] =
          Variable<String>(destinationWarehouseId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (itemsJson.present) {
      map['items_json'] = Variable<String>(itemsJson.value);
    }
    if (totalWeight.present) {
      map['total_weight'] = Variable<double>(totalWeight.value);
    }
    if (driverName.present) {
      map['driver_name'] = Variable<String>(driverName.value);
    }
    if (vehicleNumber.present) {
      map['vehicle_number'] = Variable<String>(vehicleNumber.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WarehouseTransfersCompanion(')
          ..write('id: $id, ')
          ..write('transferCode: $transferCode, ')
          ..write('sourceWarehouseId: $sourceWarehouseId, ')
          ..write('destinationWarehouseId: $destinationWarehouseId, ')
          ..write('status: $status, ')
          ..write('itemsJson: $itemsJson, ')
          ..write('totalWeight: $totalWeight, ')
          ..write('driverName: $driverName, ')
          ..write('vehicleNumber: $vehicleNumber, ')
          ..write('notes: $notes, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomerCoilOrdersTable extends CustomerCoilOrders
    with TableInfo<$CustomerCoilOrdersTable, CustomerCoilOrder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomerCoilOrdersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
      'code', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _warehouseIdMeta =
      const VerificationMeta('warehouseId');
  @override
  late final GeneratedColumn<String> warehouseId = GeneratedColumn<String>(
      'warehouse_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _ownerNameMeta =
      const VerificationMeta('ownerName');
  @override
  late final GeneratedColumn<String> ownerName = GeneratedColumn<String>(
      'owner_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
      'phone', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _materialMeta =
      const VerificationMeta('material');
  @override
  late final GeneratedColumn<String> material = GeneratedColumn<String>(
      'material', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('رول'));
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<double> weight = GeneratedColumn<double>(
      'weight', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _thicknessMeta =
      const VerificationMeta('thickness');
  @override
  late final GeneratedColumn<double> thickness = GeneratedColumn<double>(
      'thickness', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
      'width', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('received'));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _outputNotesMeta =
      const VerificationMeta('outputNotes');
  @override
  late final GeneratedColumn<String> outputNotes = GeneratedColumn<String>(
      'output_notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _sheetsJsonMeta =
      const VerificationMeta('sheetsJson');
  @override
  late final GeneratedColumn<String> sheetsJson = GeneratedColumn<String>(
      'sheets_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _scrapWeightMeta =
      const VerificationMeta('scrapWeight');
  @override
  late final GeneratedColumn<double> scrapWeight = GeneratedColumn<double>(
      'scrap_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _scrapNotesMeta =
      const VerificationMeta('scrapNotes');
  @override
  late final GeneratedColumn<String> scrapNotes = GeneratedColumn<String>(
      'scrap_notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _recipientMeta =
      const VerificationMeta('recipient');
  @override
  late final GeneratedColumn<String> recipient = GeneratedColumn<String>(
      'recipient', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _createdByNameMeta =
      const VerificationMeta('createdByName');
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
      'created_by_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _flattenedAtMeta =
      const VerificationMeta('flattenedAt');
  @override
  late final GeneratedColumn<DateTime> flattenedAt = GeneratedColumn<DateTime>(
      'flattened_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _deliveredAtMeta =
      const VerificationMeta('deliveredAt');
  @override
  late final GeneratedColumn<DateTime> deliveredAt = GeneratedColumn<DateTime>(
      'delivered_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _verifiedAtMeta =
      const VerificationMeta('verifiedAt');
  @override
  late final GeneratedColumn<DateTime> verifiedAt = GeneratedColumn<DateTime>(
      'verified_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _verifiedByNameMeta =
      const VerificationMeta('verifiedByName');
  @override
  late final GeneratedColumn<String> verifiedByName = GeneratedColumn<String>(
      'verified_by_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        code,
        warehouseId,
        ownerName,
        phone,
        material,
        weight,
        thickness,
        width,
        status,
        notes,
        outputNotes,
        sheetsJson,
        scrapWeight,
        scrapNotes,
        recipient,
        createdByName,
        flattenedAt,
        deliveredAt,
        verifiedAt,
        verifiedByName,
        syncStatus,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'customer_coil_orders';
  @override
  VerificationContext validateIntegrity(Insertable<CustomerCoilOrder> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
          _codeMeta, code.isAcceptableOrUnknown(data['code']!, _codeMeta));
    }
    if (data.containsKey('warehouse_id')) {
      context.handle(
          _warehouseIdMeta,
          warehouseId.isAcceptableOrUnknown(
              data['warehouse_id']!, _warehouseIdMeta));
    } else if (isInserting) {
      context.missing(_warehouseIdMeta);
    }
    if (data.containsKey('owner_name')) {
      context.handle(_ownerNameMeta,
          ownerName.isAcceptableOrUnknown(data['owner_name']!, _ownerNameMeta));
    } else if (isInserting) {
      context.missing(_ownerNameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
          _phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('material')) {
      context.handle(_materialMeta,
          material.isAcceptableOrUnknown(data['material']!, _materialMeta));
    }
    if (data.containsKey('weight')) {
      context.handle(_weightMeta,
          weight.isAcceptableOrUnknown(data['weight']!, _weightMeta));
    } else if (isInserting) {
      context.missing(_weightMeta);
    }
    if (data.containsKey('thickness')) {
      context.handle(_thicknessMeta,
          thickness.isAcceptableOrUnknown(data['thickness']!, _thicknessMeta));
    } else if (isInserting) {
      context.missing(_thicknessMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
          _widthMeta, width.isAcceptableOrUnknown(data['width']!, _widthMeta));
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('output_notes')) {
      context.handle(
          _outputNotesMeta,
          outputNotes.isAcceptableOrUnknown(
              data['output_notes']!, _outputNotesMeta));
    }
    if (data.containsKey('sheets_json')) {
      context.handle(
          _sheetsJsonMeta,
          sheetsJson.isAcceptableOrUnknown(
              data['sheets_json']!, _sheetsJsonMeta));
    }
    if (data.containsKey('scrap_weight')) {
      context.handle(
          _scrapWeightMeta,
          scrapWeight.isAcceptableOrUnknown(
              data['scrap_weight']!, _scrapWeightMeta));
    }
    if (data.containsKey('scrap_notes')) {
      context.handle(
          _scrapNotesMeta,
          scrapNotes.isAcceptableOrUnknown(
              data['scrap_notes']!, _scrapNotesMeta));
    }
    if (data.containsKey('recipient')) {
      context.handle(_recipientMeta,
          recipient.isAcceptableOrUnknown(data['recipient']!, _recipientMeta));
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
          _createdByNameMeta,
          createdByName.isAcceptableOrUnknown(
              data['created_by_name']!, _createdByNameMeta));
    }
    if (data.containsKey('flattened_at')) {
      context.handle(
          _flattenedAtMeta,
          flattenedAt.isAcceptableOrUnknown(
              data['flattened_at']!, _flattenedAtMeta));
    }
    if (data.containsKey('delivered_at')) {
      context.handle(
          _deliveredAtMeta,
          deliveredAt.isAcceptableOrUnknown(
              data['delivered_at']!, _deliveredAtMeta));
    }
    if (data.containsKey('verified_at')) {
      context.handle(
          _verifiedAtMeta,
          verifiedAt.isAcceptableOrUnknown(
              data['verified_at']!, _verifiedAtMeta));
    }
    if (data.containsKey('verified_by_name')) {
      context.handle(
          _verifiedByNameMeta,
          verifiedByName.isAcceptableOrUnknown(
              data['verified_by_name']!, _verifiedByNameMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomerCoilOrder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomerCoilOrder(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      code: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}code']),
      warehouseId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warehouse_id'])!,
      ownerName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}owner_name'])!,
      phone: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone'])!,
      material: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material'])!,
      weight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}weight'])!,
      thickness: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}thickness'])!,
      width: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}width'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      outputNotes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}output_notes'])!,
      sheetsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sheets_json'])!,
      scrapWeight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}scrap_weight'])!,
      scrapNotes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}scrap_notes'])!,
      recipient: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}recipient'])!,
      createdByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}created_by_name'])!,
      flattenedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}flattened_at']),
      deliveredAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}delivered_at']),
      verifiedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}verified_at']),
      verifiedByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}verified_by_name']),
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $CustomerCoilOrdersTable createAlias(String alias) {
    return $CustomerCoilOrdersTable(attachedDatabase, alias);
  }
}

class CustomerCoilOrder extends DataClass
    implements Insertable<CustomerCoilOrder> {
  final String id;
  final String? code;
  final String warehouseId;
  final String ownerName;
  final String phone;
  final String material;
  final double weight;
  final double thickness;
  final double width;
  final String status;
  final String notes;
  final String outputNotes;
  final String sheetsJson;
  final double scrapWeight;
  final String scrapNotes;
  final String recipient;
  final String createdByName;
  final DateTime? flattenedAt;
  final DateTime? deliveredAt;
  final DateTime? verifiedAt;
  final String? verifiedByName;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  const CustomerCoilOrder(
      {required this.id,
      this.code,
      required this.warehouseId,
      required this.ownerName,
      required this.phone,
      required this.material,
      required this.weight,
      required this.thickness,
      required this.width,
      required this.status,
      required this.notes,
      required this.outputNotes,
      required this.sheetsJson,
      required this.scrapWeight,
      required this.scrapNotes,
      required this.recipient,
      required this.createdByName,
      this.flattenedAt,
      this.deliveredAt,
      this.verifiedAt,
      this.verifiedByName,
      required this.syncStatus,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || code != null) {
      map['code'] = Variable<String>(code);
    }
    map['warehouse_id'] = Variable<String>(warehouseId);
    map['owner_name'] = Variable<String>(ownerName);
    map['phone'] = Variable<String>(phone);
    map['material'] = Variable<String>(material);
    map['weight'] = Variable<double>(weight);
    map['thickness'] = Variable<double>(thickness);
    map['width'] = Variable<double>(width);
    map['status'] = Variable<String>(status);
    map['notes'] = Variable<String>(notes);
    map['output_notes'] = Variable<String>(outputNotes);
    map['sheets_json'] = Variable<String>(sheetsJson);
    map['scrap_weight'] = Variable<double>(scrapWeight);
    map['scrap_notes'] = Variable<String>(scrapNotes);
    map['recipient'] = Variable<String>(recipient);
    map['created_by_name'] = Variable<String>(createdByName);
    if (!nullToAbsent || flattenedAt != null) {
      map['flattened_at'] = Variable<DateTime>(flattenedAt);
    }
    if (!nullToAbsent || deliveredAt != null) {
      map['delivered_at'] = Variable<DateTime>(deliveredAt);
    }
    if (!nullToAbsent || verifiedAt != null) {
      map['verified_at'] = Variable<DateTime>(verifiedAt);
    }
    if (!nullToAbsent || verifiedByName != null) {
      map['verified_by_name'] = Variable<String>(verifiedByName);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CustomerCoilOrdersCompanion toCompanion(bool nullToAbsent) {
    return CustomerCoilOrdersCompanion(
      id: Value(id),
      code: code == null && nullToAbsent ? const Value.absent() : Value(code),
      warehouseId: Value(warehouseId),
      ownerName: Value(ownerName),
      phone: Value(phone),
      material: Value(material),
      weight: Value(weight),
      thickness: Value(thickness),
      width: Value(width),
      status: Value(status),
      notes: Value(notes),
      outputNotes: Value(outputNotes),
      sheetsJson: Value(sheetsJson),
      scrapWeight: Value(scrapWeight),
      scrapNotes: Value(scrapNotes),
      recipient: Value(recipient),
      createdByName: Value(createdByName),
      flattenedAt: flattenedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(flattenedAt),
      deliveredAt: deliveredAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deliveredAt),
      verifiedAt: verifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedAt),
      verifiedByName: verifiedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedByName),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory CustomerCoilOrder.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomerCoilOrder(
      id: serializer.fromJson<String>(json['id']),
      code: serializer.fromJson<String?>(json['code']),
      warehouseId: serializer.fromJson<String>(json['warehouseId']),
      ownerName: serializer.fromJson<String>(json['ownerName']),
      phone: serializer.fromJson<String>(json['phone']),
      material: serializer.fromJson<String>(json['material']),
      weight: serializer.fromJson<double>(json['weight']),
      thickness: serializer.fromJson<double>(json['thickness']),
      width: serializer.fromJson<double>(json['width']),
      status: serializer.fromJson<String>(json['status']),
      notes: serializer.fromJson<String>(json['notes']),
      outputNotes: serializer.fromJson<String>(json['outputNotes']),
      sheetsJson: serializer.fromJson<String>(json['sheetsJson']),
      scrapWeight: serializer.fromJson<double>(json['scrapWeight']),
      scrapNotes: serializer.fromJson<String>(json['scrapNotes']),
      recipient: serializer.fromJson<String>(json['recipient']),
      createdByName: serializer.fromJson<String>(json['createdByName']),
      flattenedAt: serializer.fromJson<DateTime?>(json['flattenedAt']),
      deliveredAt: serializer.fromJson<DateTime?>(json['deliveredAt']),
      verifiedAt: serializer.fromJson<DateTime?>(json['verifiedAt']),
      verifiedByName: serializer.fromJson<String?>(json['verifiedByName']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'code': serializer.toJson<String?>(code),
      'warehouseId': serializer.toJson<String>(warehouseId),
      'ownerName': serializer.toJson<String>(ownerName),
      'phone': serializer.toJson<String>(phone),
      'material': serializer.toJson<String>(material),
      'weight': serializer.toJson<double>(weight),
      'thickness': serializer.toJson<double>(thickness),
      'width': serializer.toJson<double>(width),
      'status': serializer.toJson<String>(status),
      'notes': serializer.toJson<String>(notes),
      'outputNotes': serializer.toJson<String>(outputNotes),
      'sheetsJson': serializer.toJson<String>(sheetsJson),
      'scrapWeight': serializer.toJson<double>(scrapWeight),
      'scrapNotes': serializer.toJson<String>(scrapNotes),
      'recipient': serializer.toJson<String>(recipient),
      'createdByName': serializer.toJson<String>(createdByName),
      'flattenedAt': serializer.toJson<DateTime?>(flattenedAt),
      'deliveredAt': serializer.toJson<DateTime?>(deliveredAt),
      'verifiedAt': serializer.toJson<DateTime?>(verifiedAt),
      'verifiedByName': serializer.toJson<String?>(verifiedByName),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CustomerCoilOrder copyWith(
          {String? id,
          Value<String?> code = const Value.absent(),
          String? warehouseId,
          String? ownerName,
          String? phone,
          String? material,
          double? weight,
          double? thickness,
          double? width,
          String? status,
          String? notes,
          String? outputNotes,
          String? sheetsJson,
          double? scrapWeight,
          String? scrapNotes,
          String? recipient,
          String? createdByName,
          Value<DateTime?> flattenedAt = const Value.absent(),
          Value<DateTime?> deliveredAt = const Value.absent(),
          Value<DateTime?> verifiedAt = const Value.absent(),
          Value<String?> verifiedByName = const Value.absent(),
          String? syncStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      CustomerCoilOrder(
        id: id ?? this.id,
        code: code.present ? code.value : this.code,
        warehouseId: warehouseId ?? this.warehouseId,
        ownerName: ownerName ?? this.ownerName,
        phone: phone ?? this.phone,
        material: material ?? this.material,
        weight: weight ?? this.weight,
        thickness: thickness ?? this.thickness,
        width: width ?? this.width,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        outputNotes: outputNotes ?? this.outputNotes,
        sheetsJson: sheetsJson ?? this.sheetsJson,
        scrapWeight: scrapWeight ?? this.scrapWeight,
        scrapNotes: scrapNotes ?? this.scrapNotes,
        recipient: recipient ?? this.recipient,
        createdByName: createdByName ?? this.createdByName,
        flattenedAt: flattenedAt.present ? flattenedAt.value : this.flattenedAt,
        deliveredAt: deliveredAt.present ? deliveredAt.value : this.deliveredAt,
        verifiedAt: verifiedAt.present ? verifiedAt.value : this.verifiedAt,
        verifiedByName:
            verifiedByName.present ? verifiedByName.value : this.verifiedByName,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  CustomerCoilOrder copyWithCompanion(CustomerCoilOrdersCompanion data) {
    return CustomerCoilOrder(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      warehouseId:
          data.warehouseId.present ? data.warehouseId.value : this.warehouseId,
      ownerName: data.ownerName.present ? data.ownerName.value : this.ownerName,
      phone: data.phone.present ? data.phone.value : this.phone,
      material: data.material.present ? data.material.value : this.material,
      weight: data.weight.present ? data.weight.value : this.weight,
      thickness: data.thickness.present ? data.thickness.value : this.thickness,
      width: data.width.present ? data.width.value : this.width,
      status: data.status.present ? data.status.value : this.status,
      notes: data.notes.present ? data.notes.value : this.notes,
      outputNotes:
          data.outputNotes.present ? data.outputNotes.value : this.outputNotes,
      sheetsJson:
          data.sheetsJson.present ? data.sheetsJson.value : this.sheetsJson,
      scrapWeight:
          data.scrapWeight.present ? data.scrapWeight.value : this.scrapWeight,
      scrapNotes:
          data.scrapNotes.present ? data.scrapNotes.value : this.scrapNotes,
      recipient: data.recipient.present ? data.recipient.value : this.recipient,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      flattenedAt:
          data.flattenedAt.present ? data.flattenedAt.value : this.flattenedAt,
      deliveredAt:
          data.deliveredAt.present ? data.deliveredAt.value : this.deliveredAt,
      verifiedAt:
          data.verifiedAt.present ? data.verifiedAt.value : this.verifiedAt,
      verifiedByName: data.verifiedByName.present
          ? data.verifiedByName.value
          : this.verifiedByName,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomerCoilOrder(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('ownerName: $ownerName, ')
          ..write('phone: $phone, ')
          ..write('material: $material, ')
          ..write('weight: $weight, ')
          ..write('thickness: $thickness, ')
          ..write('width: $width, ')
          ..write('status: $status, ')
          ..write('notes: $notes, ')
          ..write('outputNotes: $outputNotes, ')
          ..write('sheetsJson: $sheetsJson, ')
          ..write('scrapWeight: $scrapWeight, ')
          ..write('scrapNotes: $scrapNotes, ')
          ..write('recipient: $recipient, ')
          ..write('createdByName: $createdByName, ')
          ..write('flattenedAt: $flattenedAt, ')
          ..write('deliveredAt: $deliveredAt, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('verifiedByName: $verifiedByName, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        code,
        warehouseId,
        ownerName,
        phone,
        material,
        weight,
        thickness,
        width,
        status,
        notes,
        outputNotes,
        sheetsJson,
        scrapWeight,
        scrapNotes,
        recipient,
        createdByName,
        flattenedAt,
        deliveredAt,
        verifiedAt,
        verifiedByName,
        syncStatus,
        createdAt,
        updatedAt
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomerCoilOrder &&
          other.id == this.id &&
          other.code == this.code &&
          other.warehouseId == this.warehouseId &&
          other.ownerName == this.ownerName &&
          other.phone == this.phone &&
          other.material == this.material &&
          other.weight == this.weight &&
          other.thickness == this.thickness &&
          other.width == this.width &&
          other.status == this.status &&
          other.notes == this.notes &&
          other.outputNotes == this.outputNotes &&
          other.sheetsJson == this.sheetsJson &&
          other.scrapWeight == this.scrapWeight &&
          other.scrapNotes == this.scrapNotes &&
          other.recipient == this.recipient &&
          other.createdByName == this.createdByName &&
          other.flattenedAt == this.flattenedAt &&
          other.deliveredAt == this.deliveredAt &&
          other.verifiedAt == this.verifiedAt &&
          other.verifiedByName == this.verifiedByName &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class CustomerCoilOrdersCompanion extends UpdateCompanion<CustomerCoilOrder> {
  final Value<String> id;
  final Value<String?> code;
  final Value<String> warehouseId;
  final Value<String> ownerName;
  final Value<String> phone;
  final Value<String> material;
  final Value<double> weight;
  final Value<double> thickness;
  final Value<double> width;
  final Value<String> status;
  final Value<String> notes;
  final Value<String> outputNotes;
  final Value<String> sheetsJson;
  final Value<double> scrapWeight;
  final Value<String> scrapNotes;
  final Value<String> recipient;
  final Value<String> createdByName;
  final Value<DateTime?> flattenedAt;
  final Value<DateTime?> deliveredAt;
  final Value<DateTime?> verifiedAt;
  final Value<String?> verifiedByName;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CustomerCoilOrdersCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.ownerName = const Value.absent(),
    this.phone = const Value.absent(),
    this.material = const Value.absent(),
    this.weight = const Value.absent(),
    this.thickness = const Value.absent(),
    this.width = const Value.absent(),
    this.status = const Value.absent(),
    this.notes = const Value.absent(),
    this.outputNotes = const Value.absent(),
    this.sheetsJson = const Value.absent(),
    this.scrapWeight = const Value.absent(),
    this.scrapNotes = const Value.absent(),
    this.recipient = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.flattenedAt = const Value.absent(),
    this.deliveredAt = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.verifiedByName = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomerCoilOrdersCompanion.insert({
    required String id,
    this.code = const Value.absent(),
    required String warehouseId,
    required String ownerName,
    this.phone = const Value.absent(),
    this.material = const Value.absent(),
    required double weight,
    required double thickness,
    required double width,
    this.status = const Value.absent(),
    this.notes = const Value.absent(),
    this.outputNotes = const Value.absent(),
    this.sheetsJson = const Value.absent(),
    this.scrapWeight = const Value.absent(),
    this.scrapNotes = const Value.absent(),
    this.recipient = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.flattenedAt = const Value.absent(),
    this.deliveredAt = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.verifiedByName = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        warehouseId = Value(warehouseId),
        ownerName = Value(ownerName),
        weight = Value(weight),
        thickness = Value(thickness),
        width = Value(width);
  static Insertable<CustomerCoilOrder> custom({
    Expression<String>? id,
    Expression<String>? code,
    Expression<String>? warehouseId,
    Expression<String>? ownerName,
    Expression<String>? phone,
    Expression<String>? material,
    Expression<double>? weight,
    Expression<double>? thickness,
    Expression<double>? width,
    Expression<String>? status,
    Expression<String>? notes,
    Expression<String>? outputNotes,
    Expression<String>? sheetsJson,
    Expression<double>? scrapWeight,
    Expression<String>? scrapNotes,
    Expression<String>? recipient,
    Expression<String>? createdByName,
    Expression<DateTime>? flattenedAt,
    Expression<DateTime>? deliveredAt,
    Expression<DateTime>? verifiedAt,
    Expression<String>? verifiedByName,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (warehouseId != null) 'warehouse_id': warehouseId,
      if (ownerName != null) 'owner_name': ownerName,
      if (phone != null) 'phone': phone,
      if (material != null) 'material': material,
      if (weight != null) 'weight': weight,
      if (thickness != null) 'thickness': thickness,
      if (width != null) 'width': width,
      if (status != null) 'status': status,
      if (notes != null) 'notes': notes,
      if (outputNotes != null) 'output_notes': outputNotes,
      if (sheetsJson != null) 'sheets_json': sheetsJson,
      if (scrapWeight != null) 'scrap_weight': scrapWeight,
      if (scrapNotes != null) 'scrap_notes': scrapNotes,
      if (recipient != null) 'recipient': recipient,
      if (createdByName != null) 'created_by_name': createdByName,
      if (flattenedAt != null) 'flattened_at': flattenedAt,
      if (deliveredAt != null) 'delivered_at': deliveredAt,
      if (verifiedAt != null) 'verified_at': verifiedAt,
      if (verifiedByName != null) 'verified_by_name': verifiedByName,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomerCoilOrdersCompanion copyWith(
      {Value<String>? id,
      Value<String?>? code,
      Value<String>? warehouseId,
      Value<String>? ownerName,
      Value<String>? phone,
      Value<String>? material,
      Value<double>? weight,
      Value<double>? thickness,
      Value<double>? width,
      Value<String>? status,
      Value<String>? notes,
      Value<String>? outputNotes,
      Value<String>? sheetsJson,
      Value<double>? scrapWeight,
      Value<String>? scrapNotes,
      Value<String>? recipient,
      Value<String>? createdByName,
      Value<DateTime?>? flattenedAt,
      Value<DateTime?>? deliveredAt,
      Value<DateTime?>? verifiedAt,
      Value<String?>? verifiedByName,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return CustomerCoilOrdersCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      warehouseId: warehouseId ?? this.warehouseId,
      ownerName: ownerName ?? this.ownerName,
      phone: phone ?? this.phone,
      material: material ?? this.material,
      weight: weight ?? this.weight,
      thickness: thickness ?? this.thickness,
      width: width ?? this.width,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      outputNotes: outputNotes ?? this.outputNotes,
      sheetsJson: sheetsJson ?? this.sheetsJson,
      scrapWeight: scrapWeight ?? this.scrapWeight,
      scrapNotes: scrapNotes ?? this.scrapNotes,
      recipient: recipient ?? this.recipient,
      createdByName: createdByName ?? this.createdByName,
      flattenedAt: flattenedAt ?? this.flattenedAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      verifiedByName: verifiedByName ?? this.verifiedByName,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (warehouseId.present) {
      map['warehouse_id'] = Variable<String>(warehouseId.value);
    }
    if (ownerName.present) {
      map['owner_name'] = Variable<String>(ownerName.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (material.present) {
      map['material'] = Variable<String>(material.value);
    }
    if (weight.present) {
      map['weight'] = Variable<double>(weight.value);
    }
    if (thickness.present) {
      map['thickness'] = Variable<double>(thickness.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (outputNotes.present) {
      map['output_notes'] = Variable<String>(outputNotes.value);
    }
    if (sheetsJson.present) {
      map['sheets_json'] = Variable<String>(sheetsJson.value);
    }
    if (scrapWeight.present) {
      map['scrap_weight'] = Variable<double>(scrapWeight.value);
    }
    if (scrapNotes.present) {
      map['scrap_notes'] = Variable<String>(scrapNotes.value);
    }
    if (recipient.present) {
      map['recipient'] = Variable<String>(recipient.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (flattenedAt.present) {
      map['flattened_at'] = Variable<DateTime>(flattenedAt.value);
    }
    if (deliveredAt.present) {
      map['delivered_at'] = Variable<DateTime>(deliveredAt.value);
    }
    if (verifiedAt.present) {
      map['verified_at'] = Variable<DateTime>(verifiedAt.value);
    }
    if (verifiedByName.present) {
      map['verified_by_name'] = Variable<String>(verifiedByName.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomerCoilOrdersCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('ownerName: $ownerName, ')
          ..write('phone: $phone, ')
          ..write('material: $material, ')
          ..write('weight: $weight, ')
          ..write('thickness: $thickness, ')
          ..write('width: $width, ')
          ..write('status: $status, ')
          ..write('notes: $notes, ')
          ..write('outputNotes: $outputNotes, ')
          ..write('sheetsJson: $sheetsJson, ')
          ..write('scrapWeight: $scrapWeight, ')
          ..write('scrapNotes: $scrapNotes, ')
          ..write('recipient: $recipient, ')
          ..write('createdByName: $createdByName, ')
          ..write('flattenedAt: $flattenedAt, ')
          ..write('deliveredAt: $deliveredAt, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('verifiedByName: $verifiedByName, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RollingJobsTable extends RollingJobs
    with TableInfo<$RollingJobsTable, RollingJob> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RollingJobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _movementIdMeta =
      const VerificationMeta('movementId');
  @override
  late final GeneratedColumn<String> movementId = GeneratedColumn<String>(
      'movement_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _qrCodeMeta = const VerificationMeta('qrCode');
  @override
  late final GeneratedColumn<String> qrCode = GeneratedColumn<String>(
      'qr_code', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _warehouseIdMeta =
      const VerificationMeta('warehouseId');
  @override
  late final GeneratedColumn<String> warehouseId = GeneratedColumn<String>(
      'warehouse_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
      'mode', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('partial'));
  static const VerificationMeta _consumedWeightMeta =
      const VerificationMeta('consumedWeight');
  @override
  late final GeneratedColumn<double> consumedWeight = GeneratedColumn<double>(
      'consumed_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _outputWeightMeta =
      const VerificationMeta('outputWeight');
  @override
  late final GeneratedColumn<double> outputWeight = GeneratedColumn<double>(
      'output_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _remainingWeightMeta =
      const VerificationMeta('remainingWeight');
  @override
  late final GeneratedColumn<double> remainingWeight = GeneratedColumn<double>(
      'remaining_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _scrapWeightMeta =
      const VerificationMeta('scrapWeight');
  @override
  late final GeneratedColumn<double> scrapWeight = GeneratedColumn<double>(
      'scrap_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _scrapNotesMeta =
      const VerificationMeta('scrapNotes');
  @override
  late final GeneratedColumn<String> scrapNotes = GeneratedColumn<String>(
      'scrap_notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _materialMeta =
      const VerificationMeta('material');
  @override
  late final GeneratedColumn<String> material = GeneratedColumn<String>(
      'material', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('رول'));
  static const VerificationMeta _materialSpecMeta =
      const VerificationMeta('materialSpec');
  @override
  late final GeneratedColumn<String> materialSpec = GeneratedColumn<String>(
      'material_spec', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _sourceWeightMeta =
      const VerificationMeta('sourceWeight');
  @override
  late final GeneratedColumn<double> sourceWeight = GeneratedColumn<double>(
      'source_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _sheetsJsonMeta =
      const VerificationMeta('sheetsJson');
  @override
  late final GeneratedColumn<String> sheetsJson = GeneratedColumn<String>(
      'sheets_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _createdByNameMeta =
      const VerificationMeta('createdByName');
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
      'created_by_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('synced'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        movementId,
        qrCode,
        warehouseId,
        mode,
        consumedWeight,
        outputWeight,
        remainingWeight,
        scrapWeight,
        scrapNotes,
        notes,
        material,
        materialSpec,
        sourceWeight,
        sheetsJson,
        createdByName,
        syncStatus,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rolling_jobs';
  @override
  VerificationContext validateIntegrity(Insertable<RollingJob> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('movement_id')) {
      context.handle(
          _movementIdMeta,
          movementId.isAcceptableOrUnknown(
              data['movement_id']!, _movementIdMeta));
    }
    if (data.containsKey('qr_code')) {
      context.handle(_qrCodeMeta,
          qrCode.isAcceptableOrUnknown(data['qr_code']!, _qrCodeMeta));
    }
    if (data.containsKey('warehouse_id')) {
      context.handle(
          _warehouseIdMeta,
          warehouseId.isAcceptableOrUnknown(
              data['warehouse_id']!, _warehouseIdMeta));
    }
    if (data.containsKey('mode')) {
      context.handle(
          _modeMeta, mode.isAcceptableOrUnknown(data['mode']!, _modeMeta));
    }
    if (data.containsKey('consumed_weight')) {
      context.handle(
          _consumedWeightMeta,
          consumedWeight.isAcceptableOrUnknown(
              data['consumed_weight']!, _consumedWeightMeta));
    }
    if (data.containsKey('output_weight')) {
      context.handle(
          _outputWeightMeta,
          outputWeight.isAcceptableOrUnknown(
              data['output_weight']!, _outputWeightMeta));
    }
    if (data.containsKey('remaining_weight')) {
      context.handle(
          _remainingWeightMeta,
          remainingWeight.isAcceptableOrUnknown(
              data['remaining_weight']!, _remainingWeightMeta));
    }
    if (data.containsKey('scrap_weight')) {
      context.handle(
          _scrapWeightMeta,
          scrapWeight.isAcceptableOrUnknown(
              data['scrap_weight']!, _scrapWeightMeta));
    }
    if (data.containsKey('scrap_notes')) {
      context.handle(
          _scrapNotesMeta,
          scrapNotes.isAcceptableOrUnknown(
              data['scrap_notes']!, _scrapNotesMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('material')) {
      context.handle(_materialMeta,
          material.isAcceptableOrUnknown(data['material']!, _materialMeta));
    }
    if (data.containsKey('material_spec')) {
      context.handle(
          _materialSpecMeta,
          materialSpec.isAcceptableOrUnknown(
              data['material_spec']!, _materialSpecMeta));
    }
    if (data.containsKey('source_weight')) {
      context.handle(
          _sourceWeightMeta,
          sourceWeight.isAcceptableOrUnknown(
              data['source_weight']!, _sourceWeightMeta));
    }
    if (data.containsKey('sheets_json')) {
      context.handle(
          _sheetsJsonMeta,
          sheetsJson.isAcceptableOrUnknown(
              data['sheets_json']!, _sheetsJsonMeta));
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
          _createdByNameMeta,
          createdByName.isAcceptableOrUnknown(
              data['created_by_name']!, _createdByNameMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RollingJob map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RollingJob(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      movementId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}movement_id']),
      qrCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}qr_code'])!,
      warehouseId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warehouse_id']),
      mode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mode'])!,
      consumedWeight: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}consumed_weight'])!,
      outputWeight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}output_weight'])!,
      remainingWeight: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}remaining_weight'])!,
      scrapWeight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}scrap_weight'])!,
      scrapNotes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}scrap_notes'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      material: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material'])!,
      materialSpec: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material_spec'])!,
      sourceWeight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}source_weight'])!,
      sheetsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sheets_json'])!,
      createdByName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}created_by_name'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $RollingJobsTable createAlias(String alias) {
    return $RollingJobsTable(attachedDatabase, alias);
  }
}

class RollingJob extends DataClass implements Insertable<RollingJob> {
  final String id;
  final String? movementId;
  final String qrCode;
  final String? warehouseId;
  final String mode;
  final double consumedWeight;
  final double outputWeight;
  final double remainingWeight;
  final double scrapWeight;
  final String scrapNotes;
  final String notes;
  final String material;
  final String materialSpec;
  final double sourceWeight;
  final String sheetsJson;
  final String createdByName;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  const RollingJob(
      {required this.id,
      this.movementId,
      required this.qrCode,
      this.warehouseId,
      required this.mode,
      required this.consumedWeight,
      required this.outputWeight,
      required this.remainingWeight,
      required this.scrapWeight,
      required this.scrapNotes,
      required this.notes,
      required this.material,
      required this.materialSpec,
      required this.sourceWeight,
      required this.sheetsJson,
      required this.createdByName,
      required this.syncStatus,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || movementId != null) {
      map['movement_id'] = Variable<String>(movementId);
    }
    map['qr_code'] = Variable<String>(qrCode);
    if (!nullToAbsent || warehouseId != null) {
      map['warehouse_id'] = Variable<String>(warehouseId);
    }
    map['mode'] = Variable<String>(mode);
    map['consumed_weight'] = Variable<double>(consumedWeight);
    map['output_weight'] = Variable<double>(outputWeight);
    map['remaining_weight'] = Variable<double>(remainingWeight);
    map['scrap_weight'] = Variable<double>(scrapWeight);
    map['scrap_notes'] = Variable<String>(scrapNotes);
    map['notes'] = Variable<String>(notes);
    map['material'] = Variable<String>(material);
    map['material_spec'] = Variable<String>(materialSpec);
    map['source_weight'] = Variable<double>(sourceWeight);
    map['sheets_json'] = Variable<String>(sheetsJson);
    map['created_by_name'] = Variable<String>(createdByName);
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  RollingJobsCompanion toCompanion(bool nullToAbsent) {
    return RollingJobsCompanion(
      id: Value(id),
      movementId: movementId == null && nullToAbsent
          ? const Value.absent()
          : Value(movementId),
      qrCode: Value(qrCode),
      warehouseId: warehouseId == null && nullToAbsent
          ? const Value.absent()
          : Value(warehouseId),
      mode: Value(mode),
      consumedWeight: Value(consumedWeight),
      outputWeight: Value(outputWeight),
      remainingWeight: Value(remainingWeight),
      scrapWeight: Value(scrapWeight),
      scrapNotes: Value(scrapNotes),
      notes: Value(notes),
      material: Value(material),
      materialSpec: Value(materialSpec),
      sourceWeight: Value(sourceWeight),
      sheetsJson: Value(sheetsJson),
      createdByName: Value(createdByName),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory RollingJob.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RollingJob(
      id: serializer.fromJson<String>(json['id']),
      movementId: serializer.fromJson<String?>(json['movementId']),
      qrCode: serializer.fromJson<String>(json['qrCode']),
      warehouseId: serializer.fromJson<String?>(json['warehouseId']),
      mode: serializer.fromJson<String>(json['mode']),
      consumedWeight: serializer.fromJson<double>(json['consumedWeight']),
      outputWeight: serializer.fromJson<double>(json['outputWeight']),
      remainingWeight: serializer.fromJson<double>(json['remainingWeight']),
      scrapWeight: serializer.fromJson<double>(json['scrapWeight']),
      scrapNotes: serializer.fromJson<String>(json['scrapNotes']),
      notes: serializer.fromJson<String>(json['notes']),
      material: serializer.fromJson<String>(json['material']),
      materialSpec: serializer.fromJson<String>(json['materialSpec']),
      sourceWeight: serializer.fromJson<double>(json['sourceWeight']),
      sheetsJson: serializer.fromJson<String>(json['sheetsJson']),
      createdByName: serializer.fromJson<String>(json['createdByName']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'movementId': serializer.toJson<String?>(movementId),
      'qrCode': serializer.toJson<String>(qrCode),
      'warehouseId': serializer.toJson<String?>(warehouseId),
      'mode': serializer.toJson<String>(mode),
      'consumedWeight': serializer.toJson<double>(consumedWeight),
      'outputWeight': serializer.toJson<double>(outputWeight),
      'remainingWeight': serializer.toJson<double>(remainingWeight),
      'scrapWeight': serializer.toJson<double>(scrapWeight),
      'scrapNotes': serializer.toJson<String>(scrapNotes),
      'notes': serializer.toJson<String>(notes),
      'material': serializer.toJson<String>(material),
      'materialSpec': serializer.toJson<String>(materialSpec),
      'sourceWeight': serializer.toJson<double>(sourceWeight),
      'sheetsJson': serializer.toJson<String>(sheetsJson),
      'createdByName': serializer.toJson<String>(createdByName),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  RollingJob copyWith(
          {String? id,
          Value<String?> movementId = const Value.absent(),
          String? qrCode,
          Value<String?> warehouseId = const Value.absent(),
          String? mode,
          double? consumedWeight,
          double? outputWeight,
          double? remainingWeight,
          double? scrapWeight,
          String? scrapNotes,
          String? notes,
          String? material,
          String? materialSpec,
          double? sourceWeight,
          String? sheetsJson,
          String? createdByName,
          String? syncStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      RollingJob(
        id: id ?? this.id,
        movementId: movementId.present ? movementId.value : this.movementId,
        qrCode: qrCode ?? this.qrCode,
        warehouseId: warehouseId.present ? warehouseId.value : this.warehouseId,
        mode: mode ?? this.mode,
        consumedWeight: consumedWeight ?? this.consumedWeight,
        outputWeight: outputWeight ?? this.outputWeight,
        remainingWeight: remainingWeight ?? this.remainingWeight,
        scrapWeight: scrapWeight ?? this.scrapWeight,
        scrapNotes: scrapNotes ?? this.scrapNotes,
        notes: notes ?? this.notes,
        material: material ?? this.material,
        materialSpec: materialSpec ?? this.materialSpec,
        sourceWeight: sourceWeight ?? this.sourceWeight,
        sheetsJson: sheetsJson ?? this.sheetsJson,
        createdByName: createdByName ?? this.createdByName,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  RollingJob copyWithCompanion(RollingJobsCompanion data) {
    return RollingJob(
      id: data.id.present ? data.id.value : this.id,
      movementId:
          data.movementId.present ? data.movementId.value : this.movementId,
      qrCode: data.qrCode.present ? data.qrCode.value : this.qrCode,
      warehouseId:
          data.warehouseId.present ? data.warehouseId.value : this.warehouseId,
      mode: data.mode.present ? data.mode.value : this.mode,
      consumedWeight: data.consumedWeight.present
          ? data.consumedWeight.value
          : this.consumedWeight,
      outputWeight: data.outputWeight.present
          ? data.outputWeight.value
          : this.outputWeight,
      remainingWeight: data.remainingWeight.present
          ? data.remainingWeight.value
          : this.remainingWeight,
      scrapWeight:
          data.scrapWeight.present ? data.scrapWeight.value : this.scrapWeight,
      scrapNotes:
          data.scrapNotes.present ? data.scrapNotes.value : this.scrapNotes,
      notes: data.notes.present ? data.notes.value : this.notes,
      material: data.material.present ? data.material.value : this.material,
      materialSpec: data.materialSpec.present
          ? data.materialSpec.value
          : this.materialSpec,
      sourceWeight: data.sourceWeight.present
          ? data.sourceWeight.value
          : this.sourceWeight,
      sheetsJson:
          data.sheetsJson.present ? data.sheetsJson.value : this.sheetsJson,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RollingJob(')
          ..write('id: $id, ')
          ..write('movementId: $movementId, ')
          ..write('qrCode: $qrCode, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('mode: $mode, ')
          ..write('consumedWeight: $consumedWeight, ')
          ..write('outputWeight: $outputWeight, ')
          ..write('remainingWeight: $remainingWeight, ')
          ..write('scrapWeight: $scrapWeight, ')
          ..write('scrapNotes: $scrapNotes, ')
          ..write('notes: $notes, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('sourceWeight: $sourceWeight, ')
          ..write('sheetsJson: $sheetsJson, ')
          ..write('createdByName: $createdByName, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      movementId,
      qrCode,
      warehouseId,
      mode,
      consumedWeight,
      outputWeight,
      remainingWeight,
      scrapWeight,
      scrapNotes,
      notes,
      material,
      materialSpec,
      sourceWeight,
      sheetsJson,
      createdByName,
      syncStatus,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RollingJob &&
          other.id == this.id &&
          other.movementId == this.movementId &&
          other.qrCode == this.qrCode &&
          other.warehouseId == this.warehouseId &&
          other.mode == this.mode &&
          other.consumedWeight == this.consumedWeight &&
          other.outputWeight == this.outputWeight &&
          other.remainingWeight == this.remainingWeight &&
          other.scrapWeight == this.scrapWeight &&
          other.scrapNotes == this.scrapNotes &&
          other.notes == this.notes &&
          other.material == this.material &&
          other.materialSpec == this.materialSpec &&
          other.sourceWeight == this.sourceWeight &&
          other.sheetsJson == this.sheetsJson &&
          other.createdByName == this.createdByName &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class RollingJobsCompanion extends UpdateCompanion<RollingJob> {
  final Value<String> id;
  final Value<String?> movementId;
  final Value<String> qrCode;
  final Value<String?> warehouseId;
  final Value<String> mode;
  final Value<double> consumedWeight;
  final Value<double> outputWeight;
  final Value<double> remainingWeight;
  final Value<double> scrapWeight;
  final Value<String> scrapNotes;
  final Value<String> notes;
  final Value<String> material;
  final Value<String> materialSpec;
  final Value<double> sourceWeight;
  final Value<String> sheetsJson;
  final Value<String> createdByName;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const RollingJobsCompanion({
    this.id = const Value.absent(),
    this.movementId = const Value.absent(),
    this.qrCode = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.mode = const Value.absent(),
    this.consumedWeight = const Value.absent(),
    this.outputWeight = const Value.absent(),
    this.remainingWeight = const Value.absent(),
    this.scrapWeight = const Value.absent(),
    this.scrapNotes = const Value.absent(),
    this.notes = const Value.absent(),
    this.material = const Value.absent(),
    this.materialSpec = const Value.absent(),
    this.sourceWeight = const Value.absent(),
    this.sheetsJson = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RollingJobsCompanion.insert({
    required String id,
    this.movementId = const Value.absent(),
    this.qrCode = const Value.absent(),
    this.warehouseId = const Value.absent(),
    this.mode = const Value.absent(),
    this.consumedWeight = const Value.absent(),
    this.outputWeight = const Value.absent(),
    this.remainingWeight = const Value.absent(),
    this.scrapWeight = const Value.absent(),
    this.scrapNotes = const Value.absent(),
    this.notes = const Value.absent(),
    this.material = const Value.absent(),
    this.materialSpec = const Value.absent(),
    this.sourceWeight = const Value.absent(),
    this.sheetsJson = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id);
  static Insertable<RollingJob> custom({
    Expression<String>? id,
    Expression<String>? movementId,
    Expression<String>? qrCode,
    Expression<String>? warehouseId,
    Expression<String>? mode,
    Expression<double>? consumedWeight,
    Expression<double>? outputWeight,
    Expression<double>? remainingWeight,
    Expression<double>? scrapWeight,
    Expression<String>? scrapNotes,
    Expression<String>? notes,
    Expression<String>? material,
    Expression<String>? materialSpec,
    Expression<double>? sourceWeight,
    Expression<String>? sheetsJson,
    Expression<String>? createdByName,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (movementId != null) 'movement_id': movementId,
      if (qrCode != null) 'qr_code': qrCode,
      if (warehouseId != null) 'warehouse_id': warehouseId,
      if (mode != null) 'mode': mode,
      if (consumedWeight != null) 'consumed_weight': consumedWeight,
      if (outputWeight != null) 'output_weight': outputWeight,
      if (remainingWeight != null) 'remaining_weight': remainingWeight,
      if (scrapWeight != null) 'scrap_weight': scrapWeight,
      if (scrapNotes != null) 'scrap_notes': scrapNotes,
      if (notes != null) 'notes': notes,
      if (material != null) 'material': material,
      if (materialSpec != null) 'material_spec': materialSpec,
      if (sourceWeight != null) 'source_weight': sourceWeight,
      if (sheetsJson != null) 'sheets_json': sheetsJson,
      if (createdByName != null) 'created_by_name': createdByName,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RollingJobsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? movementId,
      Value<String>? qrCode,
      Value<String?>? warehouseId,
      Value<String>? mode,
      Value<double>? consumedWeight,
      Value<double>? outputWeight,
      Value<double>? remainingWeight,
      Value<double>? scrapWeight,
      Value<String>? scrapNotes,
      Value<String>? notes,
      Value<String>? material,
      Value<String>? materialSpec,
      Value<double>? sourceWeight,
      Value<String>? sheetsJson,
      Value<String>? createdByName,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return RollingJobsCompanion(
      id: id ?? this.id,
      movementId: movementId ?? this.movementId,
      qrCode: qrCode ?? this.qrCode,
      warehouseId: warehouseId ?? this.warehouseId,
      mode: mode ?? this.mode,
      consumedWeight: consumedWeight ?? this.consumedWeight,
      outputWeight: outputWeight ?? this.outputWeight,
      remainingWeight: remainingWeight ?? this.remainingWeight,
      scrapWeight: scrapWeight ?? this.scrapWeight,
      scrapNotes: scrapNotes ?? this.scrapNotes,
      notes: notes ?? this.notes,
      material: material ?? this.material,
      materialSpec: materialSpec ?? this.materialSpec,
      sourceWeight: sourceWeight ?? this.sourceWeight,
      sheetsJson: sheetsJson ?? this.sheetsJson,
      createdByName: createdByName ?? this.createdByName,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (movementId.present) {
      map['movement_id'] = Variable<String>(movementId.value);
    }
    if (qrCode.present) {
      map['qr_code'] = Variable<String>(qrCode.value);
    }
    if (warehouseId.present) {
      map['warehouse_id'] = Variable<String>(warehouseId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (consumedWeight.present) {
      map['consumed_weight'] = Variable<double>(consumedWeight.value);
    }
    if (outputWeight.present) {
      map['output_weight'] = Variable<double>(outputWeight.value);
    }
    if (remainingWeight.present) {
      map['remaining_weight'] = Variable<double>(remainingWeight.value);
    }
    if (scrapWeight.present) {
      map['scrap_weight'] = Variable<double>(scrapWeight.value);
    }
    if (scrapNotes.present) {
      map['scrap_notes'] = Variable<String>(scrapNotes.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (material.present) {
      map['material'] = Variable<String>(material.value);
    }
    if (materialSpec.present) {
      map['material_spec'] = Variable<String>(materialSpec.value);
    }
    if (sourceWeight.present) {
      map['source_weight'] = Variable<double>(sourceWeight.value);
    }
    if (sheetsJson.present) {
      map['sheets_json'] = Variable<String>(sheetsJson.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RollingJobsCompanion(')
          ..write('id: $id, ')
          ..write('movementId: $movementId, ')
          ..write('qrCode: $qrCode, ')
          ..write('warehouseId: $warehouseId, ')
          ..write('mode: $mode, ')
          ..write('consumedWeight: $consumedWeight, ')
          ..write('outputWeight: $outputWeight, ')
          ..write('remainingWeight: $remainingWeight, ')
          ..write('scrapWeight: $scrapWeight, ')
          ..write('scrapNotes: $scrapNotes, ')
          ..write('notes: $notes, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('sourceWeight: $sourceWeight, ')
          ..write('sheetsJson: $sheetsJson, ')
          ..write('createdByName: $createdByName, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ActiveRollingSessionsTable extends ActiveRollingSessions
    with TableInfo<$ActiveRollingSessionsTable, ActiveRollingSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ActiveRollingSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _coilIdMeta = const VerificationMeta('coilId');
  @override
  late final GeneratedColumn<String> coilId = GeneratedColumn<String>(
      'coil_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _qrCodeMeta = const VerificationMeta('qrCode');
  @override
  late final GeneratedColumn<String> qrCode = GeneratedColumn<String>(
      'qr_code', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _materialMeta =
      const VerificationMeta('material');
  @override
  late final GeneratedColumn<String> material = GeneratedColumn<String>(
      'material', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('رول'));
  static const VerificationMeta _materialSpecMeta =
      const VerificationMeta('materialSpec');
  @override
  late final GeneratedColumn<String> materialSpec = GeneratedColumn<String>(
      'material_spec', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _availableWeightMeta =
      const VerificationMeta('availableWeight');
  @override
  late final GeneratedColumn<double> availableWeight = GeneratedColumn<double>(
      'available_weight', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns =>
      [coilId, qrCode, material, materialSpec, availableWeight, startedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'active_rolling_sessions';
  @override
  VerificationContext validateIntegrity(
      Insertable<ActiveRollingSession> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('coil_id')) {
      context.handle(_coilIdMeta,
          coilId.isAcceptableOrUnknown(data['coil_id']!, _coilIdMeta));
    } else if (isInserting) {
      context.missing(_coilIdMeta);
    }
    if (data.containsKey('qr_code')) {
      context.handle(_qrCodeMeta,
          qrCode.isAcceptableOrUnknown(data['qr_code']!, _qrCodeMeta));
    }
    if (data.containsKey('material')) {
      context.handle(_materialMeta,
          material.isAcceptableOrUnknown(data['material']!, _materialMeta));
    }
    if (data.containsKey('material_spec')) {
      context.handle(
          _materialSpecMeta,
          materialSpec.isAcceptableOrUnknown(
              data['material_spec']!, _materialSpecMeta));
    }
    if (data.containsKey('available_weight')) {
      context.handle(
          _availableWeightMeta,
          availableWeight.isAcceptableOrUnknown(
              data['available_weight']!, _availableWeightMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {coilId};
  @override
  ActiveRollingSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ActiveRollingSession(
      coilId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}coil_id'])!,
      qrCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}qr_code'])!,
      material: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material'])!,
      materialSpec: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}material_spec'])!,
      availableWeight: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}available_weight'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
    );
  }

  @override
  $ActiveRollingSessionsTable createAlias(String alias) {
    return $ActiveRollingSessionsTable(attachedDatabase, alias);
  }
}

class ActiveRollingSession extends DataClass
    implements Insertable<ActiveRollingSession> {
  final String coilId;
  final String qrCode;
  final String material;
  final String materialSpec;
  final double availableWeight;
  final DateTime startedAt;
  const ActiveRollingSession(
      {required this.coilId,
      required this.qrCode,
      required this.material,
      required this.materialSpec,
      required this.availableWeight,
      required this.startedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['coil_id'] = Variable<String>(coilId);
    map['qr_code'] = Variable<String>(qrCode);
    map['material'] = Variable<String>(material);
    map['material_spec'] = Variable<String>(materialSpec);
    map['available_weight'] = Variable<double>(availableWeight);
    map['started_at'] = Variable<DateTime>(startedAt);
    return map;
  }

  ActiveRollingSessionsCompanion toCompanion(bool nullToAbsent) {
    return ActiveRollingSessionsCompanion(
      coilId: Value(coilId),
      qrCode: Value(qrCode),
      material: Value(material),
      materialSpec: Value(materialSpec),
      availableWeight: Value(availableWeight),
      startedAt: Value(startedAt),
    );
  }

  factory ActiveRollingSession.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ActiveRollingSession(
      coilId: serializer.fromJson<String>(json['coilId']),
      qrCode: serializer.fromJson<String>(json['qrCode']),
      material: serializer.fromJson<String>(json['material']),
      materialSpec: serializer.fromJson<String>(json['materialSpec']),
      availableWeight: serializer.fromJson<double>(json['availableWeight']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'coilId': serializer.toJson<String>(coilId),
      'qrCode': serializer.toJson<String>(qrCode),
      'material': serializer.toJson<String>(material),
      'materialSpec': serializer.toJson<String>(materialSpec),
      'availableWeight': serializer.toJson<double>(availableWeight),
      'startedAt': serializer.toJson<DateTime>(startedAt),
    };
  }

  ActiveRollingSession copyWith(
          {String? coilId,
          String? qrCode,
          String? material,
          String? materialSpec,
          double? availableWeight,
          DateTime? startedAt}) =>
      ActiveRollingSession(
        coilId: coilId ?? this.coilId,
        qrCode: qrCode ?? this.qrCode,
        material: material ?? this.material,
        materialSpec: materialSpec ?? this.materialSpec,
        availableWeight: availableWeight ?? this.availableWeight,
        startedAt: startedAt ?? this.startedAt,
      );
  ActiveRollingSession copyWithCompanion(ActiveRollingSessionsCompanion data) {
    return ActiveRollingSession(
      coilId: data.coilId.present ? data.coilId.value : this.coilId,
      qrCode: data.qrCode.present ? data.qrCode.value : this.qrCode,
      material: data.material.present ? data.material.value : this.material,
      materialSpec: data.materialSpec.present
          ? data.materialSpec.value
          : this.materialSpec,
      availableWeight: data.availableWeight.present
          ? data.availableWeight.value
          : this.availableWeight,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ActiveRollingSession(')
          ..write('coilId: $coilId, ')
          ..write('qrCode: $qrCode, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('availableWeight: $availableWeight, ')
          ..write('startedAt: $startedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      coilId, qrCode, material, materialSpec, availableWeight, startedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActiveRollingSession &&
          other.coilId == this.coilId &&
          other.qrCode == this.qrCode &&
          other.material == this.material &&
          other.materialSpec == this.materialSpec &&
          other.availableWeight == this.availableWeight &&
          other.startedAt == this.startedAt);
}

class ActiveRollingSessionsCompanion
    extends UpdateCompanion<ActiveRollingSession> {
  final Value<String> coilId;
  final Value<String> qrCode;
  final Value<String> material;
  final Value<String> materialSpec;
  final Value<double> availableWeight;
  final Value<DateTime> startedAt;
  final Value<int> rowid;
  const ActiveRollingSessionsCompanion({
    this.coilId = const Value.absent(),
    this.qrCode = const Value.absent(),
    this.material = const Value.absent(),
    this.materialSpec = const Value.absent(),
    this.availableWeight = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ActiveRollingSessionsCompanion.insert({
    required String coilId,
    this.qrCode = const Value.absent(),
    this.material = const Value.absent(),
    this.materialSpec = const Value.absent(),
    this.availableWeight = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : coilId = Value(coilId);
  static Insertable<ActiveRollingSession> custom({
    Expression<String>? coilId,
    Expression<String>? qrCode,
    Expression<String>? material,
    Expression<String>? materialSpec,
    Expression<double>? availableWeight,
    Expression<DateTime>? startedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (coilId != null) 'coil_id': coilId,
      if (qrCode != null) 'qr_code': qrCode,
      if (material != null) 'material': material,
      if (materialSpec != null) 'material_spec': materialSpec,
      if (availableWeight != null) 'available_weight': availableWeight,
      if (startedAt != null) 'started_at': startedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ActiveRollingSessionsCompanion copyWith(
      {Value<String>? coilId,
      Value<String>? qrCode,
      Value<String>? material,
      Value<String>? materialSpec,
      Value<double>? availableWeight,
      Value<DateTime>? startedAt,
      Value<int>? rowid}) {
    return ActiveRollingSessionsCompanion(
      coilId: coilId ?? this.coilId,
      qrCode: qrCode ?? this.qrCode,
      material: material ?? this.material,
      materialSpec: materialSpec ?? this.materialSpec,
      availableWeight: availableWeight ?? this.availableWeight,
      startedAt: startedAt ?? this.startedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (coilId.present) {
      map['coil_id'] = Variable<String>(coilId.value);
    }
    if (qrCode.present) {
      map['qr_code'] = Variable<String>(qrCode.value);
    }
    if (material.present) {
      map['material'] = Variable<String>(material.value);
    }
    if (materialSpec.present) {
      map['material_spec'] = Variable<String>(materialSpec.value);
    }
    if (availableWeight.present) {
      map['available_weight'] = Variable<double>(availableWeight.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ActiveRollingSessionsCompanion(')
          ..write('coilId: $coilId, ')
          ..write('qrCode: $qrCode, ')
          ..write('material: $material, ')
          ..write('materialSpec: $materialSpec, ')
          ..write('availableWeight: $availableWeight, ')
          ..write('startedAt: $startedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImportPurchasePricesTable extends ImportPurchasePrices
    with TableInfo<$ImportPurchasePricesTable, ImportPurchasePrice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImportPurchasePricesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _movementIdMeta =
      const VerificationMeta('movementId');
  @override
  late final GeneratedColumn<String> movementId = GeneratedColumn<String>(
      'movement_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _unitPriceMeta =
      const VerificationMeta('unitPrice');
  @override
  late final GeneratedColumn<double> unitPrice = GeneratedColumn<double>(
      'unit_price', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _totalCostMeta =
      const VerificationMeta('totalCost');
  @override
  late final GeneratedColumn<double> totalCost = GeneratedColumn<double>(
      'total_cost', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _pricedByNameMeta =
      const VerificationMeta('pricedByName');
  @override
  late final GeneratedColumn<String> pricedByName = GeneratedColumn<String>(
      'priced_by_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _pricedAtMeta =
      const VerificationMeta('pricedAt');
  @override
  late final GeneratedColumn<DateTime> pricedAt = GeneratedColumn<DateTime>(
      'priced_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _verifiedMeta =
      const VerificationMeta('verified');
  @override
  late final GeneratedColumn<bool> verified = GeneratedColumn<bool>(
      'verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("verified" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('synced'));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        movementId,
        unitPrice,
        totalCost,
        notes,
        pricedByName,
        pricedAt,
        verified,
        syncStatus,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'import_purchase_prices';
  @override
  VerificationContext validateIntegrity(
      Insertable<ImportPurchasePrice> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('movement_id')) {
      context.handle(
          _movementIdMeta,
          movementId.isAcceptableOrUnknown(
              data['movement_id']!, _movementIdMeta));
    } else if (isInserting) {
      context.missing(_movementIdMeta);
    }
    if (data.containsKey('unit_price')) {
      context.handle(_unitPriceMeta,
          unitPrice.isAcceptableOrUnknown(data['unit_price']!, _unitPriceMeta));
    }
    if (data.containsKey('total_cost')) {
      context.handle(_totalCostMeta,
          totalCost.isAcceptableOrUnknown(data['total_cost']!, _totalCostMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('priced_by_name')) {
      context.handle(
          _pricedByNameMeta,
          pricedByName.isAcceptableOrUnknown(
              data['priced_by_name']!, _pricedByNameMeta));
    }
    if (data.containsKey('priced_at')) {
      context.handle(_pricedAtMeta,
          pricedAt.isAcceptableOrUnknown(data['priced_at']!, _pricedAtMeta));
    }
    if (data.containsKey('verified')) {
      context.handle(_verifiedMeta,
          verified.isAcceptableOrUnknown(data['verified']!, _verifiedMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportPurchasePrice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportPurchasePrice(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      movementId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}movement_id'])!,
      unitPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}unit_price'])!,
      totalCost: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}total_cost'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      pricedByName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}priced_by_name'])!,
      pricedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}priced_at'])!,
      verified: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}verified'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $ImportPurchasePricesTable createAlias(String alias) {
    return $ImportPurchasePricesTable(attachedDatabase, alias);
  }
}

class ImportPurchasePrice extends DataClass
    implements Insertable<ImportPurchasePrice> {
  final String id;
  final String movementId;
  final double unitPrice;
  final double totalCost;
  final String notes;
  final String pricedByName;
  final DateTime pricedAt;
  final bool verified;
  final String syncStatus;
  final DateTime updatedAt;
  const ImportPurchasePrice(
      {required this.id,
      required this.movementId,
      required this.unitPrice,
      required this.totalCost,
      required this.notes,
      required this.pricedByName,
      required this.pricedAt,
      required this.verified,
      required this.syncStatus,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['movement_id'] = Variable<String>(movementId);
    map['unit_price'] = Variable<double>(unitPrice);
    map['total_cost'] = Variable<double>(totalCost);
    map['notes'] = Variable<String>(notes);
    map['priced_by_name'] = Variable<String>(pricedByName);
    map['priced_at'] = Variable<DateTime>(pricedAt);
    map['verified'] = Variable<bool>(verified);
    map['sync_status'] = Variable<String>(syncStatus);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ImportPurchasePricesCompanion toCompanion(bool nullToAbsent) {
    return ImportPurchasePricesCompanion(
      id: Value(id),
      movementId: Value(movementId),
      unitPrice: Value(unitPrice),
      totalCost: Value(totalCost),
      notes: Value(notes),
      pricedByName: Value(pricedByName),
      pricedAt: Value(pricedAt),
      verified: Value(verified),
      syncStatus: Value(syncStatus),
      updatedAt: Value(updatedAt),
    );
  }

  factory ImportPurchasePrice.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportPurchasePrice(
      id: serializer.fromJson<String>(json['id']),
      movementId: serializer.fromJson<String>(json['movementId']),
      unitPrice: serializer.fromJson<double>(json['unitPrice']),
      totalCost: serializer.fromJson<double>(json['totalCost']),
      notes: serializer.fromJson<String>(json['notes']),
      pricedByName: serializer.fromJson<String>(json['pricedByName']),
      pricedAt: serializer.fromJson<DateTime>(json['pricedAt']),
      verified: serializer.fromJson<bool>(json['verified']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'movementId': serializer.toJson<String>(movementId),
      'unitPrice': serializer.toJson<double>(unitPrice),
      'totalCost': serializer.toJson<double>(totalCost),
      'notes': serializer.toJson<String>(notes),
      'pricedByName': serializer.toJson<String>(pricedByName),
      'pricedAt': serializer.toJson<DateTime>(pricedAt),
      'verified': serializer.toJson<bool>(verified),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ImportPurchasePrice copyWith(
          {String? id,
          String? movementId,
          double? unitPrice,
          double? totalCost,
          String? notes,
          String? pricedByName,
          DateTime? pricedAt,
          bool? verified,
          String? syncStatus,
          DateTime? updatedAt}) =>
      ImportPurchasePrice(
        id: id ?? this.id,
        movementId: movementId ?? this.movementId,
        unitPrice: unitPrice ?? this.unitPrice,
        totalCost: totalCost ?? this.totalCost,
        notes: notes ?? this.notes,
        pricedByName: pricedByName ?? this.pricedByName,
        pricedAt: pricedAt ?? this.pricedAt,
        verified: verified ?? this.verified,
        syncStatus: syncStatus ?? this.syncStatus,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  ImportPurchasePrice copyWithCompanion(ImportPurchasePricesCompanion data) {
    return ImportPurchasePrice(
      id: data.id.present ? data.id.value : this.id,
      movementId:
          data.movementId.present ? data.movementId.value : this.movementId,
      unitPrice: data.unitPrice.present ? data.unitPrice.value : this.unitPrice,
      totalCost: data.totalCost.present ? data.totalCost.value : this.totalCost,
      notes: data.notes.present ? data.notes.value : this.notes,
      pricedByName: data.pricedByName.present
          ? data.pricedByName.value
          : this.pricedByName,
      pricedAt: data.pricedAt.present ? data.pricedAt.value : this.pricedAt,
      verified: data.verified.present ? data.verified.value : this.verified,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportPurchasePrice(')
          ..write('id: $id, ')
          ..write('movementId: $movementId, ')
          ..write('unitPrice: $unitPrice, ')
          ..write('totalCost: $totalCost, ')
          ..write('notes: $notes, ')
          ..write('pricedByName: $pricedByName, ')
          ..write('pricedAt: $pricedAt, ')
          ..write('verified: $verified, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, movementId, unitPrice, totalCost, notes,
      pricedByName, pricedAt, verified, syncStatus, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportPurchasePrice &&
          other.id == this.id &&
          other.movementId == this.movementId &&
          other.unitPrice == this.unitPrice &&
          other.totalCost == this.totalCost &&
          other.notes == this.notes &&
          other.pricedByName == this.pricedByName &&
          other.pricedAt == this.pricedAt &&
          other.verified == this.verified &&
          other.syncStatus == this.syncStatus &&
          other.updatedAt == this.updatedAt);
}

class ImportPurchasePricesCompanion
    extends UpdateCompanion<ImportPurchasePrice> {
  final Value<String> id;
  final Value<String> movementId;
  final Value<double> unitPrice;
  final Value<double> totalCost;
  final Value<String> notes;
  final Value<String> pricedByName;
  final Value<DateTime> pricedAt;
  final Value<bool> verified;
  final Value<String> syncStatus;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ImportPurchasePricesCompanion({
    this.id = const Value.absent(),
    this.movementId = const Value.absent(),
    this.unitPrice = const Value.absent(),
    this.totalCost = const Value.absent(),
    this.notes = const Value.absent(),
    this.pricedByName = const Value.absent(),
    this.pricedAt = const Value.absent(),
    this.verified = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImportPurchasePricesCompanion.insert({
    required String id,
    required String movementId,
    this.unitPrice = const Value.absent(),
    this.totalCost = const Value.absent(),
    this.notes = const Value.absent(),
    this.pricedByName = const Value.absent(),
    this.pricedAt = const Value.absent(),
    this.verified = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        movementId = Value(movementId);
  static Insertable<ImportPurchasePrice> custom({
    Expression<String>? id,
    Expression<String>? movementId,
    Expression<double>? unitPrice,
    Expression<double>? totalCost,
    Expression<String>? notes,
    Expression<String>? pricedByName,
    Expression<DateTime>? pricedAt,
    Expression<bool>? verified,
    Expression<String>? syncStatus,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (movementId != null) 'movement_id': movementId,
      if (unitPrice != null) 'unit_price': unitPrice,
      if (totalCost != null) 'total_cost': totalCost,
      if (notes != null) 'notes': notes,
      if (pricedByName != null) 'priced_by_name': pricedByName,
      if (pricedAt != null) 'priced_at': pricedAt,
      if (verified != null) 'verified': verified,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImportPurchasePricesCompanion copyWith(
      {Value<String>? id,
      Value<String>? movementId,
      Value<double>? unitPrice,
      Value<double>? totalCost,
      Value<String>? notes,
      Value<String>? pricedByName,
      Value<DateTime>? pricedAt,
      Value<bool>? verified,
      Value<String>? syncStatus,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return ImportPurchasePricesCompanion(
      id: id ?? this.id,
      movementId: movementId ?? this.movementId,
      unitPrice: unitPrice ?? this.unitPrice,
      totalCost: totalCost ?? this.totalCost,
      notes: notes ?? this.notes,
      pricedByName: pricedByName ?? this.pricedByName,
      pricedAt: pricedAt ?? this.pricedAt,
      verified: verified ?? this.verified,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (movementId.present) {
      map['movement_id'] = Variable<String>(movementId.value);
    }
    if (unitPrice.present) {
      map['unit_price'] = Variable<double>(unitPrice.value);
    }
    if (totalCost.present) {
      map['total_cost'] = Variable<double>(totalCost.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (pricedByName.present) {
      map['priced_by_name'] = Variable<String>(pricedByName.value);
    }
    if (pricedAt.present) {
      map['priced_at'] = Variable<DateTime>(pricedAt.value);
    }
    if (verified.present) {
      map['verified'] = Variable<bool>(verified.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImportPurchasePricesCompanion(')
          ..write('id: $id, ')
          ..write('movementId: $movementId, ')
          ..write('unitPrice: $unitPrice, ')
          ..write('totalCost: $totalCost, ')
          ..write('notes: $notes, ')
          ..write('pricedByName: $pricedByName, ')
          ..write('pricedAt: $pricedAt, ')
          ..write('verified: $verified, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueTable extends SyncQueue
    with TableInfo<$SyncQueueTable, SyncQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityTypeMeta =
      const VerificationMeta('entityType');
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
      'entity_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _operationMeta =
      const VerificationMeta('operation');
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
      'operation', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _rpcNameMeta =
      const VerificationMeta('rpcName');
  @override
  late final GeneratedColumn<String> rpcName = GeneratedColumn<String>(
      'rpc_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _localFilePathsJsonMeta =
      const VerificationMeta('localFilePathsJson');
  @override
  late final GeneratedColumn<String> localFilePathsJson =
      GeneratedColumn<String>('local_file_paths_json', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant('[]'));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _retryCountMeta =
      const VerificationMeta('retryCount');
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
      'retry_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _lastErrorMeta =
      const VerificationMeta('lastError');
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
      'last_error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        entityType,
        operation,
        rpcName,
        payloadJson,
        localFilePathsJson,
        status,
        retryCount,
        lastError,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue';
  @override
  VerificationContext validateIntegrity(Insertable<SyncQueueData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
          _entityTypeMeta,
          entityType.isAcceptableOrUnknown(
              data['entity_type']!, _entityTypeMeta));
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(_operationMeta,
          operation.isAcceptableOrUnknown(data['operation']!, _operationMeta));
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('rpc_name')) {
      context.handle(_rpcNameMeta,
          rpcName.isAcceptableOrUnknown(data['rpc_name']!, _rpcNameMeta));
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('local_file_paths_json')) {
      context.handle(
          _localFilePathsJsonMeta,
          localFilePathsJson.isAcceptableOrUnknown(
              data['local_file_paths_json']!, _localFilePathsJsonMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('retry_count')) {
      context.handle(
          _retryCountMeta,
          retryCount.isAcceptableOrUnknown(
              data['retry_count']!, _retryCountMeta));
    }
    if (data.containsKey('last_error')) {
      context.handle(_lastErrorMeta,
          lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      entityType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_type'])!,
      operation: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}operation'])!,
      rpcName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}rpc_name']),
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      localFilePathsJson: attachedDatabase.typeMapping.read(DriftSqlType.string,
          data['${effectivePrefix}local_file_paths_json'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      retryCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}retry_count'])!,
      lastError: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}last_error']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $SyncQueueTable createAlias(String alias) {
    return $SyncQueueTable(attachedDatabase, alias);
  }
}

class SyncQueueData extends DataClass implements Insertable<SyncQueueData> {
  final String id;
  final String entityType;
  final String operation;
  final String? rpcName;
  final String payloadJson;
  final String localFilePathsJson;
  final String status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;
  const SyncQueueData(
      {required this.id,
      required this.entityType,
      required this.operation,
      this.rpcName,
      required this.payloadJson,
      required this.localFilePathsJson,
      required this.status,
      required this.retryCount,
      this.lastError,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['entity_type'] = Variable<String>(entityType);
    map['operation'] = Variable<String>(operation);
    if (!nullToAbsent || rpcName != null) {
      map['rpc_name'] = Variable<String>(rpcName);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['local_file_paths_json'] = Variable<String>(localFilePathsJson);
    map['status'] = Variable<String>(status);
    map['retry_count'] = Variable<int>(retryCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SyncQueueCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueCompanion(
      id: Value(id),
      entityType: Value(entityType),
      operation: Value(operation),
      rpcName: rpcName == null && nullToAbsent
          ? const Value.absent()
          : Value(rpcName),
      payloadJson: Value(payloadJson),
      localFilePathsJson: Value(localFilePathsJson),
      status: Value(status),
      retryCount: Value(retryCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncQueueData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueData(
      id: serializer.fromJson<String>(json['id']),
      entityType: serializer.fromJson<String>(json['entityType']),
      operation: serializer.fromJson<String>(json['operation']),
      rpcName: serializer.fromJson<String?>(json['rpcName']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      localFilePathsJson:
          serializer.fromJson<String>(json['localFilePathsJson']),
      status: serializer.fromJson<String>(json['status']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entityType': serializer.toJson<String>(entityType),
      'operation': serializer.toJson<String>(operation),
      'rpcName': serializer.toJson<String?>(rpcName),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'localFilePathsJson': serializer.toJson<String>(localFilePathsJson),
      'status': serializer.toJson<String>(status),
      'retryCount': serializer.toJson<int>(retryCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SyncQueueData copyWith(
          {String? id,
          String? entityType,
          String? operation,
          Value<String?> rpcName = const Value.absent(),
          String? payloadJson,
          String? localFilePathsJson,
          String? status,
          int? retryCount,
          Value<String?> lastError = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      SyncQueueData(
        id: id ?? this.id,
        entityType: entityType ?? this.entityType,
        operation: operation ?? this.operation,
        rpcName: rpcName.present ? rpcName.value : this.rpcName,
        payloadJson: payloadJson ?? this.payloadJson,
        localFilePathsJson: localFilePathsJson ?? this.localFilePathsJson,
        status: status ?? this.status,
        retryCount: retryCount ?? this.retryCount,
        lastError: lastError.present ? lastError.value : this.lastError,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SyncQueueData copyWithCompanion(SyncQueueCompanion data) {
    return SyncQueueData(
      id: data.id.present ? data.id.value : this.id,
      entityType:
          data.entityType.present ? data.entityType.value : this.entityType,
      operation: data.operation.present ? data.operation.value : this.operation,
      rpcName: data.rpcName.present ? data.rpcName.value : this.rpcName,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      localFilePathsJson: data.localFilePathsJson.present
          ? data.localFilePathsJson.value
          : this.localFilePathsJson,
      status: data.status.present ? data.status.value : this.status,
      retryCount:
          data.retryCount.present ? data.retryCount.value : this.retryCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueData(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('operation: $operation, ')
          ..write('rpcName: $rpcName, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('localFilePathsJson: $localFilePathsJson, ')
          ..write('status: $status, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      entityType,
      operation,
      rpcName,
      payloadJson,
      localFilePathsJson,
      status,
      retryCount,
      lastError,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueData &&
          other.id == this.id &&
          other.entityType == this.entityType &&
          other.operation == this.operation &&
          other.rpcName == this.rpcName &&
          other.payloadJson == this.payloadJson &&
          other.localFilePathsJson == this.localFilePathsJson &&
          other.status == this.status &&
          other.retryCount == this.retryCount &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SyncQueueCompanion extends UpdateCompanion<SyncQueueData> {
  final Value<String> id;
  final Value<String> entityType;
  final Value<String> operation;
  final Value<String?> rpcName;
  final Value<String> payloadJson;
  final Value<String> localFilePathsJson;
  final Value<String> status;
  final Value<int> retryCount;
  final Value<String?> lastError;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SyncQueueCompanion({
    this.id = const Value.absent(),
    this.entityType = const Value.absent(),
    this.operation = const Value.absent(),
    this.rpcName = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.localFilePathsJson = const Value.absent(),
    this.status = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncQueueCompanion.insert({
    required String id,
    required String entityType,
    required String operation,
    this.rpcName = const Value.absent(),
    required String payloadJson,
    this.localFilePathsJson = const Value.absent(),
    this.status = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        entityType = Value(entityType),
        operation = Value(operation),
        payloadJson = Value(payloadJson);
  static Insertable<SyncQueueData> custom({
    Expression<String>? id,
    Expression<String>? entityType,
    Expression<String>? operation,
    Expression<String>? rpcName,
    Expression<String>? payloadJson,
    Expression<String>? localFilePathsJson,
    Expression<String>? status,
    Expression<int>? retryCount,
    Expression<String>? lastError,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityType != null) 'entity_type': entityType,
      if (operation != null) 'operation': operation,
      if (rpcName != null) 'rpc_name': rpcName,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (localFilePathsJson != null)
        'local_file_paths_json': localFilePathsJson,
      if (status != null) 'status': status,
      if (retryCount != null) 'retry_count': retryCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncQueueCompanion copyWith(
      {Value<String>? id,
      Value<String>? entityType,
      Value<String>? operation,
      Value<String?>? rpcName,
      Value<String>? payloadJson,
      Value<String>? localFilePathsJson,
      Value<String>? status,
      Value<int>? retryCount,
      Value<String?>? lastError,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return SyncQueueCompanion(
      id: id ?? this.id,
      entityType: entityType ?? this.entityType,
      operation: operation ?? this.operation,
      rpcName: rpcName ?? this.rpcName,
      payloadJson: payloadJson ?? this.payloadJson,
      localFilePathsJson: localFilePathsJson ?? this.localFilePathsJson,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (rpcName.present) {
      map['rpc_name'] = Variable<String>(rpcName.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (localFilePathsJson.present) {
      map['local_file_paths_json'] = Variable<String>(localFilePathsJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueCompanion(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('operation: $operation, ')
          ..write('rpcName: $rpcName, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('localFilePathsJson: $localFilePathsJson, ')
          ..write('status: $status, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncMetaTable extends SyncMeta
    with TableInfo<$SyncMetaTable, SyncMetaData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _tableKeyMeta =
      const VerificationMeta('tableKey');
  @override
  late final GeneratedColumn<String> tableKey = GeneratedColumn<String>(
      'table_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _lastSyncedAtMeta =
      const VerificationMeta('lastSyncedAt');
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
      'last_synced_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [tableKey, lastSyncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_meta';
  @override
  VerificationContext validateIntegrity(Insertable<SyncMetaData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('table_key')) {
      context.handle(_tableKeyMeta,
          tableKey.isAcceptableOrUnknown(data['table_key']!, _tableKeyMeta));
    } else if (isInserting) {
      context.missing(_tableKeyMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
          _lastSyncedAtMeta,
          lastSyncedAt.isAcceptableOrUnknown(
              data['last_synced_at']!, _lastSyncedAtMeta));
    } else if (isInserting) {
      context.missing(_lastSyncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {tableKey};
  @override
  SyncMetaData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncMetaData(
      tableKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}table_key'])!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}last_synced_at'])!,
    );
  }

  @override
  $SyncMetaTable createAlias(String alias) {
    return $SyncMetaTable(attachedDatabase, alias);
  }
}

class SyncMetaData extends DataClass implements Insertable<SyncMetaData> {
  final String tableKey;
  final DateTime lastSyncedAt;
  const SyncMetaData({required this.tableKey, required this.lastSyncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['table_key'] = Variable<String>(tableKey);
    map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    return map;
  }

  SyncMetaCompanion toCompanion(bool nullToAbsent) {
    return SyncMetaCompanion(
      tableKey: Value(tableKey),
      lastSyncedAt: Value(lastSyncedAt),
    );
  }

  factory SyncMetaData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncMetaData(
      tableKey: serializer.fromJson<String>(json['tableKey']),
      lastSyncedAt: serializer.fromJson<DateTime>(json['lastSyncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'tableKey': serializer.toJson<String>(tableKey),
      'lastSyncedAt': serializer.toJson<DateTime>(lastSyncedAt),
    };
  }

  SyncMetaData copyWith({String? tableKey, DateTime? lastSyncedAt}) =>
      SyncMetaData(
        tableKey: tableKey ?? this.tableKey,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );
  SyncMetaData copyWithCompanion(SyncMetaCompanion data) {
    return SyncMetaData(
      tableKey: data.tableKey.present ? data.tableKey.value : this.tableKey,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetaData(')
          ..write('tableKey: $tableKey, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(tableKey, lastSyncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncMetaData &&
          other.tableKey == this.tableKey &&
          other.lastSyncedAt == this.lastSyncedAt);
}

class SyncMetaCompanion extends UpdateCompanion<SyncMetaData> {
  final Value<String> tableKey;
  final Value<DateTime> lastSyncedAt;
  final Value<int> rowid;
  const SyncMetaCompanion({
    this.tableKey = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncMetaCompanion.insert({
    required String tableKey,
    required DateTime lastSyncedAt,
    this.rowid = const Value.absent(),
  })  : tableKey = Value(tableKey),
        lastSyncedAt = Value(lastSyncedAt);
  static Insertable<SyncMetaData> custom({
    Expression<String>? tableKey,
    Expression<DateTime>? lastSyncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (tableKey != null) 'table_key': tableKey,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncMetaCompanion copyWith(
      {Value<String>? tableKey,
      Value<DateTime>? lastSyncedAt,
      Value<int>? rowid}) {
    return SyncMetaCompanion(
      tableKey: tableKey ?? this.tableKey,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (tableKey.present) {
      map['table_key'] = Variable<String>(tableKey.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetaCompanion(')
          ..write('tableKey: $tableKey, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $WarehousesTable warehouses = $WarehousesTable(this);
  late final $MaterialsTable materials = $MaterialsTable(this);
  late final $MaterialSpecsTable materialSpecs = $MaterialSpecsTable(this);
  late final $DirectoryEntriesTable directoryEntries =
      $DirectoryEntriesTable(this);
  late final $MovementsTable movements = $MovementsTable(this);
  late final $InvoicesTable invoices = $InvoicesTable(this);
  late final $InvoiceItemsTable invoiceItems = $InvoiceItemsTable(this);
  late final $ImportAttachmentBatchesTable importAttachmentBatches =
      $ImportAttachmentBatchesTable(this);
  late final $WarehouseTransfersTable warehouseTransfers =
      $WarehouseTransfersTable(this);
  late final $CustomerCoilOrdersTable customerCoilOrders =
      $CustomerCoilOrdersTable(this);
  late final $RollingJobsTable rollingJobs = $RollingJobsTable(this);
  late final $ActiveRollingSessionsTable activeRollingSessions =
      $ActiveRollingSessionsTable(this);
  late final $ImportPurchasePricesTable importPurchasePrices =
      $ImportPurchasePricesTable(this);
  late final $SyncQueueTable syncQueue = $SyncQueueTable(this);
  late final $SyncMetaTable syncMeta = $SyncMetaTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        warehouses,
        materials,
        materialSpecs,
        directoryEntries,
        movements,
        invoices,
        invoiceItems,
        importAttachmentBatches,
        warehouseTransfers,
        customerCoilOrders,
        rollingJobs,
        activeRollingSessions,
        importPurchasePrices,
        syncQueue,
        syncMeta
      ];
}

typedef $$WarehousesTableCreateCompanionBuilder = WarehousesCompanion Function({
  required String id,
  required String name,
  Value<String> servicesJson,
  Value<String> invoiceAddress,
  Value<String> invoicePhones,
  Value<String> invoiceFooterNote,
  Value<bool> active,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$WarehousesTableUpdateCompanionBuilder = WarehousesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> servicesJson,
  Value<String> invoiceAddress,
  Value<String> invoicePhones,
  Value<String> invoiceFooterNote,
  Value<bool> active,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$WarehousesTableFilterComposer
    extends Composer<_$AppDatabase, $WarehousesTable> {
  $$WarehousesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get servicesJson => $composableBuilder(
      column: $table.servicesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get invoiceAddress => $composableBuilder(
      column: $table.invoiceAddress,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get invoicePhones => $composableBuilder(
      column: $table.invoicePhones, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get invoiceFooterNote => $composableBuilder(
      column: $table.invoiceFooterNote,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get active => $composableBuilder(
      column: $table.active, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$WarehousesTableOrderingComposer
    extends Composer<_$AppDatabase, $WarehousesTable> {
  $$WarehousesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get servicesJson => $composableBuilder(
      column: $table.servicesJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get invoiceAddress => $composableBuilder(
      column: $table.invoiceAddress,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get invoicePhones => $composableBuilder(
      column: $table.invoicePhones,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get invoiceFooterNote => $composableBuilder(
      column: $table.invoiceFooterNote,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get active => $composableBuilder(
      column: $table.active, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$WarehousesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WarehousesTable> {
  $$WarehousesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get servicesJson => $composableBuilder(
      column: $table.servicesJson, builder: (column) => column);

  GeneratedColumn<String> get invoiceAddress => $composableBuilder(
      column: $table.invoiceAddress, builder: (column) => column);

  GeneratedColumn<String> get invoicePhones => $composableBuilder(
      column: $table.invoicePhones, builder: (column) => column);

  GeneratedColumn<String> get invoiceFooterNote => $composableBuilder(
      column: $table.invoiceFooterNote, builder: (column) => column);

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$WarehousesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $WarehousesTable,
    Warehouse,
    $$WarehousesTableFilterComposer,
    $$WarehousesTableOrderingComposer,
    $$WarehousesTableAnnotationComposer,
    $$WarehousesTableCreateCompanionBuilder,
    $$WarehousesTableUpdateCompanionBuilder,
    (Warehouse, BaseReferences<_$AppDatabase, $WarehousesTable, Warehouse>),
    Warehouse,
    PrefetchHooks Function()> {
  $$WarehousesTableTableManager(_$AppDatabase db, $WarehousesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WarehousesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WarehousesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WarehousesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> servicesJson = const Value.absent(),
            Value<String> invoiceAddress = const Value.absent(),
            Value<String> invoicePhones = const Value.absent(),
            Value<String> invoiceFooterNote = const Value.absent(),
            Value<bool> active = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WarehousesCompanion(
            id: id,
            name: name,
            servicesJson: servicesJson,
            invoiceAddress: invoiceAddress,
            invoicePhones: invoicePhones,
            invoiceFooterNote: invoiceFooterNote,
            active: active,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            Value<String> servicesJson = const Value.absent(),
            Value<String> invoiceAddress = const Value.absent(),
            Value<String> invoicePhones = const Value.absent(),
            Value<String> invoiceFooterNote = const Value.absent(),
            Value<bool> active = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WarehousesCompanion.insert(
            id: id,
            name: name,
            servicesJson: servicesJson,
            invoiceAddress: invoiceAddress,
            invoicePhones: invoicePhones,
            invoiceFooterNote: invoiceFooterNote,
            active: active,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$WarehousesTable, Warehouse>(table),
                    BaseReferences<_$AppDatabase, $WarehousesTable, Warehouse>(
                        db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$WarehousesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $WarehousesTable,
    Warehouse,
    $$WarehousesTableFilterComposer,
    $$WarehousesTableOrderingComposer,
    $$WarehousesTableAnnotationComposer,
    $$WarehousesTableCreateCompanionBuilder,
    $$WarehousesTableUpdateCompanionBuilder,
    (Warehouse, BaseReferences<_$AppDatabase, $WarehousesTable, Warehouse>),
    Warehouse,
    PrefetchHooks Function()>;
typedef $$MaterialsTableCreateCompanionBuilder = MaterialsCompanion Function({
  required String id,
  required String name,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$MaterialsTableUpdateCompanionBuilder = MaterialsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$MaterialsTableFilterComposer
    extends Composer<_$AppDatabase, $MaterialsTable> {
  $$MaterialsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$MaterialsTableOrderingComposer
    extends Composer<_$AppDatabase, $MaterialsTable> {
  $$MaterialsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$MaterialsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MaterialsTable> {
  $$MaterialsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MaterialsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MaterialsTable,
    Material,
    $$MaterialsTableFilterComposer,
    $$MaterialsTableOrderingComposer,
    $$MaterialsTableAnnotationComposer,
    $$MaterialsTableCreateCompanionBuilder,
    $$MaterialsTableUpdateCompanionBuilder,
    (Material, BaseReferences<_$AppDatabase, $MaterialsTable, Material>),
    Material,
    PrefetchHooks Function()> {
  $$MaterialsTableTableManager(_$AppDatabase db, $MaterialsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MaterialsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MaterialsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MaterialsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MaterialsCompanion(
            id: id,
            name: name,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MaterialsCompanion.insert(
            id: id,
            name: name,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$MaterialsTable, Material>(table),
                    BaseReferences<_$AppDatabase, $MaterialsTable, Material>(
                        db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MaterialsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MaterialsTable,
    Material,
    $$MaterialsTableFilterComposer,
    $$MaterialsTableOrderingComposer,
    $$MaterialsTableAnnotationComposer,
    $$MaterialsTableCreateCompanionBuilder,
    $$MaterialsTableUpdateCompanionBuilder,
    (Material, BaseReferences<_$AppDatabase, $MaterialsTable, Material>),
    Material,
    PrefetchHooks Function()>;
typedef $$MaterialSpecsTableCreateCompanionBuilder = MaterialSpecsCompanion
    Function({
  required String id,
  Value<String?> materialId,
  required String name,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$MaterialSpecsTableUpdateCompanionBuilder = MaterialSpecsCompanion
    Function({
  Value<String> id,
  Value<String?> materialId,
  Value<String> name,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$MaterialSpecsTableFilterComposer
    extends Composer<_$AppDatabase, $MaterialSpecsTable> {
  $$MaterialSpecsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get materialId => $composableBuilder(
      column: $table.materialId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$MaterialSpecsTableOrderingComposer
    extends Composer<_$AppDatabase, $MaterialSpecsTable> {
  $$MaterialSpecsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get materialId => $composableBuilder(
      column: $table.materialId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$MaterialSpecsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MaterialSpecsTable> {
  $$MaterialSpecsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get materialId => $composableBuilder(
      column: $table.materialId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MaterialSpecsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MaterialSpecsTable,
    MaterialSpec,
    $$MaterialSpecsTableFilterComposer,
    $$MaterialSpecsTableOrderingComposer,
    $$MaterialSpecsTableAnnotationComposer,
    $$MaterialSpecsTableCreateCompanionBuilder,
    $$MaterialSpecsTableUpdateCompanionBuilder,
    (
      MaterialSpec,
      BaseReferences<_$AppDatabase, $MaterialSpecsTable, MaterialSpec>
    ),
    MaterialSpec,
    PrefetchHooks Function()> {
  $$MaterialSpecsTableTableManager(_$AppDatabase db, $MaterialSpecsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MaterialSpecsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MaterialSpecsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MaterialSpecsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> materialId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MaterialSpecsCompanion(
            id: id,
            materialId: materialId,
            name: name,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> materialId = const Value.absent(),
            required String name,
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MaterialSpecsCompanion.insert(
            id: id,
            materialId: materialId,
            name: name,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$MaterialSpecsTable, MaterialSpec>(table),
                    BaseReferences<_$AppDatabase, $MaterialSpecsTable,
                        MaterialSpec>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MaterialSpecsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MaterialSpecsTable,
    MaterialSpec,
    $$MaterialSpecsTableFilterComposer,
    $$MaterialSpecsTableOrderingComposer,
    $$MaterialSpecsTableAnnotationComposer,
    $$MaterialSpecsTableCreateCompanionBuilder,
    $$MaterialSpecsTableUpdateCompanionBuilder,
    (
      MaterialSpec,
      BaseReferences<_$AppDatabase, $MaterialSpecsTable, MaterialSpec>
    ),
    MaterialSpec,
    PrefetchHooks Function()>;
typedef $$DirectoryEntriesTableCreateCompanionBuilder
    = DirectoryEntriesCompanion Function({
  required String id,
  required String kind,
  required String name,
  Value<String> phone,
  Value<String> notes,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$DirectoryEntriesTableUpdateCompanionBuilder
    = DirectoryEntriesCompanion Function({
  Value<String> id,
  Value<String> kind,
  Value<String> name,
  Value<String> phone,
  Value<String> notes,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$DirectoryEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $DirectoryEntriesTable> {
  $$DirectoryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$DirectoryEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $DirectoryEntriesTable> {
  $$DirectoryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$DirectoryEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DirectoryEntriesTable> {
  $$DirectoryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DirectoryEntriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $DirectoryEntriesTable,
    DirectoryEntry,
    $$DirectoryEntriesTableFilterComposer,
    $$DirectoryEntriesTableOrderingComposer,
    $$DirectoryEntriesTableAnnotationComposer,
    $$DirectoryEntriesTableCreateCompanionBuilder,
    $$DirectoryEntriesTableUpdateCompanionBuilder,
    (
      DirectoryEntry,
      BaseReferences<_$AppDatabase, $DirectoryEntriesTable, DirectoryEntry>
    ),
    DirectoryEntry,
    PrefetchHooks Function()> {
  $$DirectoryEntriesTableTableManager(
      _$AppDatabase db, $DirectoryEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DirectoryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DirectoryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DirectoryEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> phone = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DirectoryEntriesCompanion(
            id: id,
            kind: kind,
            name: name,
            phone: phone,
            notes: notes,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String kind,
            required String name,
            Value<String> phone = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DirectoryEntriesCompanion.insert(
            id: id,
            kind: kind,
            name: name,
            phone: phone,
            notes: notes,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$DirectoryEntriesTable, DirectoryEntry>(table),
                    BaseReferences<_$AppDatabase, $DirectoryEntriesTable,
                        DirectoryEntry>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$DirectoryEntriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $DirectoryEntriesTable,
    DirectoryEntry,
    $$DirectoryEntriesTableFilterComposer,
    $$DirectoryEntriesTableOrderingComposer,
    $$DirectoryEntriesTableAnnotationComposer,
    $$DirectoryEntriesTableCreateCompanionBuilder,
    $$DirectoryEntriesTableUpdateCompanionBuilder,
    (
      DirectoryEntry,
      BaseReferences<_$AppDatabase, $DirectoryEntriesTable, DirectoryEntry>
    ),
    DirectoryEntry,
    PrefetchHooks Function()>;
typedef $$MovementsTableCreateCompanionBuilder = MovementsCompanion Function({
  required String id,
  Value<String?> qrCode,
  required String kind,
  Value<String> ownership,
  Value<String> stockClass,
  required double weight,
  Value<int> itemCount,
  required String material,
  Value<String?> materialSpec,
  Value<String?> partyName,
  Value<String?> driverName,
  Value<String?> vehicleNumber,
  Value<String?> notes,
  Value<String?> warehouseId,
  Value<String?> returnOf,
  Value<String?> returnReason,
  Value<String?> transferId,
  Value<String?> invoiceNumber,
  Value<String?> rollingJobId,
  Value<String?> sourceMovementId,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> imageUrl,
  Value<String?> localImagePath,
  Value<bool> verified,
  Value<DateTime?> verifiedAt,
  Value<String?> verifiedByName,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$MovementsTableUpdateCompanionBuilder = MovementsCompanion Function({
  Value<String> id,
  Value<String?> qrCode,
  Value<String> kind,
  Value<String> ownership,
  Value<String> stockClass,
  Value<double> weight,
  Value<int> itemCount,
  Value<String> material,
  Value<String?> materialSpec,
  Value<String?> partyName,
  Value<String?> driverName,
  Value<String?> vehicleNumber,
  Value<String?> notes,
  Value<String?> warehouseId,
  Value<String?> returnOf,
  Value<String?> returnReason,
  Value<String?> transferId,
  Value<String?> invoiceNumber,
  Value<String?> rollingJobId,
  Value<String?> sourceMovementId,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> imageUrl,
  Value<String?> localImagePath,
  Value<bool> verified,
  Value<DateTime?> verifiedAt,
  Value<String?> verifiedByName,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$MovementsTableFilterComposer
    extends Composer<_$AppDatabase, $MovementsTable> {
  $$MovementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get qrCode => $composableBuilder(
      column: $table.qrCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ownership => $composableBuilder(
      column: $table.ownership, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get stockClass => $composableBuilder(
      column: $table.stockClass, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get itemCount => $composableBuilder(
      column: $table.itemCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get partyName => $composableBuilder(
      column: $table.partyName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get returnOf => $composableBuilder(
      column: $table.returnOf, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get returnReason => $composableBuilder(
      column: $table.returnReason, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get transferId => $composableBuilder(
      column: $table.transferId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get invoiceNumber => $composableBuilder(
      column: $table.invoiceNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rollingJobId => $composableBuilder(
      column: $table.rollingJobId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceMovementId => $composableBuilder(
      column: $table.sourceMovementId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdBy => $composableBuilder(
      column: $table.createdBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imageUrl => $composableBuilder(
      column: $table.imageUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localImagePath => $composableBuilder(
      column: $table.localImagePath,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$MovementsTableOrderingComposer
    extends Composer<_$AppDatabase, $MovementsTable> {
  $$MovementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get qrCode => $composableBuilder(
      column: $table.qrCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ownership => $composableBuilder(
      column: $table.ownership, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get stockClass => $composableBuilder(
      column: $table.stockClass, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get itemCount => $composableBuilder(
      column: $table.itemCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get partyName => $composableBuilder(
      column: $table.partyName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get returnOf => $composableBuilder(
      column: $table.returnOf, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get returnReason => $composableBuilder(
      column: $table.returnReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get transferId => $composableBuilder(
      column: $table.transferId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get invoiceNumber => $composableBuilder(
      column: $table.invoiceNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rollingJobId => $composableBuilder(
      column: $table.rollingJobId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceMovementId => $composableBuilder(
      column: $table.sourceMovementId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdBy => $composableBuilder(
      column: $table.createdBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdByName => $composableBuilder(
      column: $table.createdByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imageUrl => $composableBuilder(
      column: $table.imageUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localImagePath => $composableBuilder(
      column: $table.localImagePath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$MovementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MovementsTable> {
  $$MovementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get qrCode =>
      $composableBuilder(column: $table.qrCode, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get ownership =>
      $composableBuilder(column: $table.ownership, builder: (column) => column);

  GeneratedColumn<String> get stockClass => $composableBuilder(
      column: $table.stockClass, builder: (column) => column);

  GeneratedColumn<double> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<int> get itemCount =>
      $composableBuilder(column: $table.itemCount, builder: (column) => column);

  GeneratedColumn<String> get material =>
      $composableBuilder(column: $table.material, builder: (column) => column);

  GeneratedColumn<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => column);

  GeneratedColumn<String> get partyName =>
      $composableBuilder(column: $table.partyName, builder: (column) => column);

  GeneratedColumn<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => column);

  GeneratedColumn<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => column);

  GeneratedColumn<String> get returnOf =>
      $composableBuilder(column: $table.returnOf, builder: (column) => column);

  GeneratedColumn<String> get returnReason => $composableBuilder(
      column: $table.returnReason, builder: (column) => column);

  GeneratedColumn<String> get transferId => $composableBuilder(
      column: $table.transferId, builder: (column) => column);

  GeneratedColumn<String> get invoiceNumber => $composableBuilder(
      column: $table.invoiceNumber, builder: (column) => column);

  GeneratedColumn<String> get rollingJobId => $composableBuilder(
      column: $table.rollingJobId, builder: (column) => column);

  GeneratedColumn<String> get sourceMovementId => $composableBuilder(
      column: $table.sourceMovementId, builder: (column) => column);

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => column);

  GeneratedColumn<String> get imageUrl =>
      $composableBuilder(column: $table.imageUrl, builder: (column) => column);

  GeneratedColumn<String> get localImagePath => $composableBuilder(
      column: $table.localImagePath, builder: (column) => column);

  GeneratedColumn<bool> get verified =>
      $composableBuilder(column: $table.verified, builder: (column) => column);

  GeneratedColumn<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => column);

  GeneratedColumn<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MovementsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MovementsTable,
    Movement,
    $$MovementsTableFilterComposer,
    $$MovementsTableOrderingComposer,
    $$MovementsTableAnnotationComposer,
    $$MovementsTableCreateCompanionBuilder,
    $$MovementsTableUpdateCompanionBuilder,
    (Movement, BaseReferences<_$AppDatabase, $MovementsTable, Movement>),
    Movement,
    PrefetchHooks Function()> {
  $$MovementsTableTableManager(_$AppDatabase db, $MovementsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MovementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MovementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MovementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> qrCode = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<String> ownership = const Value.absent(),
            Value<String> stockClass = const Value.absent(),
            Value<double> weight = const Value.absent(),
            Value<int> itemCount = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<String?> materialSpec = const Value.absent(),
            Value<String?> partyName = const Value.absent(),
            Value<String?> driverName = const Value.absent(),
            Value<String?> vehicleNumber = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> warehouseId = const Value.absent(),
            Value<String?> returnOf = const Value.absent(),
            Value<String?> returnReason = const Value.absent(),
            Value<String?> transferId = const Value.absent(),
            Value<String?> invoiceNumber = const Value.absent(),
            Value<String?> rollingJobId = const Value.absent(),
            Value<String?> sourceMovementId = const Value.absent(),
            Value<String?> createdBy = const Value.absent(),
            Value<String?> createdByName = const Value.absent(),
            Value<String?> imageUrl = const Value.absent(),
            Value<String?> localImagePath = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<DateTime?> verifiedAt = const Value.absent(),
            Value<String?> verifiedByName = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MovementsCompanion(
            id: id,
            qrCode: qrCode,
            kind: kind,
            ownership: ownership,
            stockClass: stockClass,
            weight: weight,
            itemCount: itemCount,
            material: material,
            materialSpec: materialSpec,
            partyName: partyName,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            warehouseId: warehouseId,
            returnOf: returnOf,
            returnReason: returnReason,
            transferId: transferId,
            invoiceNumber: invoiceNumber,
            rollingJobId: rollingJobId,
            sourceMovementId: sourceMovementId,
            createdBy: createdBy,
            createdByName: createdByName,
            imageUrl: imageUrl,
            localImagePath: localImagePath,
            verified: verified,
            verifiedAt: verifiedAt,
            verifiedByName: verifiedByName,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> qrCode = const Value.absent(),
            required String kind,
            Value<String> ownership = const Value.absent(),
            Value<String> stockClass = const Value.absent(),
            required double weight,
            Value<int> itemCount = const Value.absent(),
            required String material,
            Value<String?> materialSpec = const Value.absent(),
            Value<String?> partyName = const Value.absent(),
            Value<String?> driverName = const Value.absent(),
            Value<String?> vehicleNumber = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> warehouseId = const Value.absent(),
            Value<String?> returnOf = const Value.absent(),
            Value<String?> returnReason = const Value.absent(),
            Value<String?> transferId = const Value.absent(),
            Value<String?> invoiceNumber = const Value.absent(),
            Value<String?> rollingJobId = const Value.absent(),
            Value<String?> sourceMovementId = const Value.absent(),
            Value<String?> createdBy = const Value.absent(),
            Value<String?> createdByName = const Value.absent(),
            Value<String?> imageUrl = const Value.absent(),
            Value<String?> localImagePath = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<DateTime?> verifiedAt = const Value.absent(),
            Value<String?> verifiedByName = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MovementsCompanion.insert(
            id: id,
            qrCode: qrCode,
            kind: kind,
            ownership: ownership,
            stockClass: stockClass,
            weight: weight,
            itemCount: itemCount,
            material: material,
            materialSpec: materialSpec,
            partyName: partyName,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            warehouseId: warehouseId,
            returnOf: returnOf,
            returnReason: returnReason,
            transferId: transferId,
            invoiceNumber: invoiceNumber,
            rollingJobId: rollingJobId,
            sourceMovementId: sourceMovementId,
            createdBy: createdBy,
            createdByName: createdByName,
            imageUrl: imageUrl,
            localImagePath: localImagePath,
            verified: verified,
            verifiedAt: verifiedAt,
            verifiedByName: verifiedByName,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$MovementsTable, Movement>(table),
                    BaseReferences<_$AppDatabase, $MovementsTable, Movement>(
                        db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MovementsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MovementsTable,
    Movement,
    $$MovementsTableFilterComposer,
    $$MovementsTableOrderingComposer,
    $$MovementsTableAnnotationComposer,
    $$MovementsTableCreateCompanionBuilder,
    $$MovementsTableUpdateCompanionBuilder,
    (Movement, BaseReferences<_$AppDatabase, $MovementsTable, Movement>),
    Movement,
    PrefetchHooks Function()>;
typedef $$InvoicesTableCreateCompanionBuilder = InvoicesCompanion Function({
  required String id,
  Value<String?> invoiceNumber,
  required String customerName,
  Value<String?> driverName,
  Value<String?> vehicleNumber,
  Value<String?> notes,
  Value<String?> createdByName,
  Value<double> total,
  Value<bool> priced,
  Value<double?> pricedTotal,
  Value<String?> pricedByName,
  Value<DateTime?> pricedAt,
  Value<bool> verified,
  Value<DateTime?> verifiedAt,
  Value<String?> verifiedByName,
  Value<String?> warehouseId,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$InvoicesTableUpdateCompanionBuilder = InvoicesCompanion Function({
  Value<String> id,
  Value<String?> invoiceNumber,
  Value<String> customerName,
  Value<String?> driverName,
  Value<String?> vehicleNumber,
  Value<String?> notes,
  Value<String?> createdByName,
  Value<double> total,
  Value<bool> priced,
  Value<double?> pricedTotal,
  Value<String?> pricedByName,
  Value<DateTime?> pricedAt,
  Value<bool> verified,
  Value<DateTime?> verifiedAt,
  Value<String?> verifiedByName,
  Value<String?> warehouseId,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$InvoicesTableFilterComposer
    extends Composer<_$AppDatabase, $InvoicesTable> {
  $$InvoicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get invoiceNumber => $composableBuilder(
      column: $table.invoiceNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get customerName => $composableBuilder(
      column: $table.customerName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get total => $composableBuilder(
      column: $table.total, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get priced => $composableBuilder(
      column: $table.priced, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get pricedTotal => $composableBuilder(
      column: $table.pricedTotal, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pricedByName => $composableBuilder(
      column: $table.pricedByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get pricedAt => $composableBuilder(
      column: $table.pricedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$InvoicesTableOrderingComposer
    extends Composer<_$AppDatabase, $InvoicesTable> {
  $$InvoicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get invoiceNumber => $composableBuilder(
      column: $table.invoiceNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get customerName => $composableBuilder(
      column: $table.customerName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdByName => $composableBuilder(
      column: $table.createdByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get total => $composableBuilder(
      column: $table.total, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get priced => $composableBuilder(
      column: $table.priced, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get pricedTotal => $composableBuilder(
      column: $table.pricedTotal, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pricedByName => $composableBuilder(
      column: $table.pricedByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get pricedAt => $composableBuilder(
      column: $table.pricedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$InvoicesTableAnnotationComposer
    extends Composer<_$AppDatabase, $InvoicesTable> {
  $$InvoicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get invoiceNumber => $composableBuilder(
      column: $table.invoiceNumber, builder: (column) => column);

  GeneratedColumn<String> get customerName => $composableBuilder(
      column: $table.customerName, builder: (column) => column);

  GeneratedColumn<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => column);

  GeneratedColumn<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => column);

  GeneratedColumn<double> get total =>
      $composableBuilder(column: $table.total, builder: (column) => column);

  GeneratedColumn<bool> get priced =>
      $composableBuilder(column: $table.priced, builder: (column) => column);

  GeneratedColumn<double> get pricedTotal => $composableBuilder(
      column: $table.pricedTotal, builder: (column) => column);

  GeneratedColumn<String> get pricedByName => $composableBuilder(
      column: $table.pricedByName, builder: (column) => column);

  GeneratedColumn<DateTime> get pricedAt =>
      $composableBuilder(column: $table.pricedAt, builder: (column) => column);

  GeneratedColumn<bool> get verified =>
      $composableBuilder(column: $table.verified, builder: (column) => column);

  GeneratedColumn<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => column);

  GeneratedColumn<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName, builder: (column) => column);

  GeneratedColumn<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$InvoicesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $InvoicesTable,
    Invoice,
    $$InvoicesTableFilterComposer,
    $$InvoicesTableOrderingComposer,
    $$InvoicesTableAnnotationComposer,
    $$InvoicesTableCreateCompanionBuilder,
    $$InvoicesTableUpdateCompanionBuilder,
    (Invoice, BaseReferences<_$AppDatabase, $InvoicesTable, Invoice>),
    Invoice,
    PrefetchHooks Function()> {
  $$InvoicesTableTableManager(_$AppDatabase db, $InvoicesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InvoicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InvoicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InvoicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> invoiceNumber = const Value.absent(),
            Value<String> customerName = const Value.absent(),
            Value<String?> driverName = const Value.absent(),
            Value<String?> vehicleNumber = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> createdByName = const Value.absent(),
            Value<double> total = const Value.absent(),
            Value<bool> priced = const Value.absent(),
            Value<double?> pricedTotal = const Value.absent(),
            Value<String?> pricedByName = const Value.absent(),
            Value<DateTime?> pricedAt = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<DateTime?> verifiedAt = const Value.absent(),
            Value<String?> verifiedByName = const Value.absent(),
            Value<String?> warehouseId = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InvoicesCompanion(
            id: id,
            invoiceNumber: invoiceNumber,
            customerName: customerName,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            createdByName: createdByName,
            total: total,
            priced: priced,
            pricedTotal: pricedTotal,
            pricedByName: pricedByName,
            pricedAt: pricedAt,
            verified: verified,
            verifiedAt: verifiedAt,
            verifiedByName: verifiedByName,
            warehouseId: warehouseId,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> invoiceNumber = const Value.absent(),
            required String customerName,
            Value<String?> driverName = const Value.absent(),
            Value<String?> vehicleNumber = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> createdByName = const Value.absent(),
            Value<double> total = const Value.absent(),
            Value<bool> priced = const Value.absent(),
            Value<double?> pricedTotal = const Value.absent(),
            Value<String?> pricedByName = const Value.absent(),
            Value<DateTime?> pricedAt = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<DateTime?> verifiedAt = const Value.absent(),
            Value<String?> verifiedByName = const Value.absent(),
            Value<String?> warehouseId = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InvoicesCompanion.insert(
            id: id,
            invoiceNumber: invoiceNumber,
            customerName: customerName,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            createdByName: createdByName,
            total: total,
            priced: priced,
            pricedTotal: pricedTotal,
            pricedByName: pricedByName,
            pricedAt: pricedAt,
            verified: verified,
            verifiedAt: verifiedAt,
            verifiedByName: verifiedByName,
            warehouseId: warehouseId,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$InvoicesTable, Invoice>(table),
                    BaseReferences<_$AppDatabase, $InvoicesTable, Invoice>(
                        db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$InvoicesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $InvoicesTable,
    Invoice,
    $$InvoicesTableFilterComposer,
    $$InvoicesTableOrderingComposer,
    $$InvoicesTableAnnotationComposer,
    $$InvoicesTableCreateCompanionBuilder,
    $$InvoicesTableUpdateCompanionBuilder,
    (Invoice, BaseReferences<_$AppDatabase, $InvoicesTable, Invoice>),
    Invoice,
    PrefetchHooks Function()>;
typedef $$InvoiceItemsTableCreateCompanionBuilder = InvoiceItemsCompanion
    Function({
  required String id,
  required String invoiceId,
  required String material,
  Value<String?> materialSpec,
  Value<double?> weight,
  Value<double?> quantity,
  Value<double?> unitPrice,
  Value<double?> lineTotal,
  Value<int> rowid,
});
typedef $$InvoiceItemsTableUpdateCompanionBuilder = InvoiceItemsCompanion
    Function({
  Value<String> id,
  Value<String> invoiceId,
  Value<String> material,
  Value<String?> materialSpec,
  Value<double?> weight,
  Value<double?> quantity,
  Value<double?> unitPrice,
  Value<double?> lineTotal,
  Value<int> rowid,
});

class $$InvoiceItemsTableFilterComposer
    extends Composer<_$AppDatabase, $InvoiceItemsTable> {
  $$InvoiceItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get invoiceId => $composableBuilder(
      column: $table.invoiceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get quantity => $composableBuilder(
      column: $table.quantity, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get unitPrice => $composableBuilder(
      column: $table.unitPrice, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lineTotal => $composableBuilder(
      column: $table.lineTotal, builder: (column) => ColumnFilters(column));
}

class $$InvoiceItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $InvoiceItemsTable> {
  $$InvoiceItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get invoiceId => $composableBuilder(
      column: $table.invoiceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get quantity => $composableBuilder(
      column: $table.quantity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get unitPrice => $composableBuilder(
      column: $table.unitPrice, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lineTotal => $composableBuilder(
      column: $table.lineTotal, builder: (column) => ColumnOrderings(column));
}

class $$InvoiceItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $InvoiceItemsTable> {
  $$InvoiceItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get invoiceId =>
      $composableBuilder(column: $table.invoiceId, builder: (column) => column);

  GeneratedColumn<String> get material =>
      $composableBuilder(column: $table.material, builder: (column) => column);

  GeneratedColumn<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => column);

  GeneratedColumn<double> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<double> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<double> get unitPrice =>
      $composableBuilder(column: $table.unitPrice, builder: (column) => column);

  GeneratedColumn<double> get lineTotal =>
      $composableBuilder(column: $table.lineTotal, builder: (column) => column);
}

class $$InvoiceItemsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $InvoiceItemsTable,
    InvoiceItem,
    $$InvoiceItemsTableFilterComposer,
    $$InvoiceItemsTableOrderingComposer,
    $$InvoiceItemsTableAnnotationComposer,
    $$InvoiceItemsTableCreateCompanionBuilder,
    $$InvoiceItemsTableUpdateCompanionBuilder,
    (
      InvoiceItem,
      BaseReferences<_$AppDatabase, $InvoiceItemsTable, InvoiceItem>
    ),
    InvoiceItem,
    PrefetchHooks Function()> {
  $$InvoiceItemsTableTableManager(_$AppDatabase db, $InvoiceItemsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InvoiceItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InvoiceItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InvoiceItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> invoiceId = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<String?> materialSpec = const Value.absent(),
            Value<double?> weight = const Value.absent(),
            Value<double?> quantity = const Value.absent(),
            Value<double?> unitPrice = const Value.absent(),
            Value<double?> lineTotal = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InvoiceItemsCompanion(
            id: id,
            invoiceId: invoiceId,
            material: material,
            materialSpec: materialSpec,
            weight: weight,
            quantity: quantity,
            unitPrice: unitPrice,
            lineTotal: lineTotal,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String invoiceId,
            required String material,
            Value<String?> materialSpec = const Value.absent(),
            Value<double?> weight = const Value.absent(),
            Value<double?> quantity = const Value.absent(),
            Value<double?> unitPrice = const Value.absent(),
            Value<double?> lineTotal = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InvoiceItemsCompanion.insert(
            id: id,
            invoiceId: invoiceId,
            material: material,
            materialSpec: materialSpec,
            weight: weight,
            quantity: quantity,
            unitPrice: unitPrice,
            lineTotal: lineTotal,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$InvoiceItemsTable, InvoiceItem>(table),
                    BaseReferences<_$AppDatabase, $InvoiceItemsTable,
                        InvoiceItem>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$InvoiceItemsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $InvoiceItemsTable,
    InvoiceItem,
    $$InvoiceItemsTableFilterComposer,
    $$InvoiceItemsTableOrderingComposer,
    $$InvoiceItemsTableAnnotationComposer,
    $$InvoiceItemsTableCreateCompanionBuilder,
    $$InvoiceItemsTableUpdateCompanionBuilder,
    (
      InvoiceItem,
      BaseReferences<_$AppDatabase, $InvoiceItemsTable, InvoiceItem>
    ),
    InvoiceItem,
    PrefetchHooks Function()>;
typedef $$ImportAttachmentBatchesTableCreateCompanionBuilder
    = ImportAttachmentBatchesCompanion Function({
  required String id,
  Value<String?> batchCode,
  required String warehouseId,
  required String movementIdsJson,
  Value<double> totalWeight,
  Value<String> driverName,
  Value<String> vehicleNumber,
  Value<String> notes,
  Value<String> localImagePathsJson,
  Value<String> remoteImagesJson,
  Value<String> createdByName,
  Value<String?> reviewedByName,
  Value<bool> reviewed,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$ImportAttachmentBatchesTableUpdateCompanionBuilder
    = ImportAttachmentBatchesCompanion Function({
  Value<String> id,
  Value<String?> batchCode,
  Value<String> warehouseId,
  Value<String> movementIdsJson,
  Value<double> totalWeight,
  Value<String> driverName,
  Value<String> vehicleNumber,
  Value<String> notes,
  Value<String> localImagePathsJson,
  Value<String> remoteImagesJson,
  Value<String> createdByName,
  Value<String?> reviewedByName,
  Value<bool> reviewed,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ImportAttachmentBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $ImportAttachmentBatchesTable> {
  $$ImportAttachmentBatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get batchCode => $composableBuilder(
      column: $table.batchCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get movementIdsJson => $composableBuilder(
      column: $table.movementIdsJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get totalWeight => $composableBuilder(
      column: $table.totalWeight, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localImagePathsJson => $composableBuilder(
      column: $table.localImagePathsJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteImagesJson => $composableBuilder(
      column: $table.remoteImagesJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reviewedByName => $composableBuilder(
      column: $table.reviewedByName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get reviewed => $composableBuilder(
      column: $table.reviewed, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$ImportAttachmentBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $ImportAttachmentBatchesTable> {
  $$ImportAttachmentBatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get batchCode => $composableBuilder(
      column: $table.batchCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get movementIdsJson => $composableBuilder(
      column: $table.movementIdsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get totalWeight => $composableBuilder(
      column: $table.totalWeight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localImagePathsJson => $composableBuilder(
      column: $table.localImagePathsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteImagesJson => $composableBuilder(
      column: $table.remoteImagesJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdByName => $composableBuilder(
      column: $table.createdByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reviewedByName => $composableBuilder(
      column: $table.reviewedByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get reviewed => $composableBuilder(
      column: $table.reviewed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ImportAttachmentBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImportAttachmentBatchesTable> {
  $$ImportAttachmentBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get batchCode =>
      $composableBuilder(column: $table.batchCode, builder: (column) => column);

  GeneratedColumn<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => column);

  GeneratedColumn<String> get movementIdsJson => $composableBuilder(
      column: $table.movementIdsJson, builder: (column) => column);

  GeneratedColumn<double> get totalWeight => $composableBuilder(
      column: $table.totalWeight, builder: (column) => column);

  GeneratedColumn<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => column);

  GeneratedColumn<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get localImagePathsJson => $composableBuilder(
      column: $table.localImagePathsJson, builder: (column) => column);

  GeneratedColumn<String> get remoteImagesJson => $composableBuilder(
      column: $table.remoteImagesJson, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => column);

  GeneratedColumn<String> get reviewedByName => $composableBuilder(
      column: $table.reviewedByName, builder: (column) => column);

  GeneratedColumn<bool> get reviewed =>
      $composableBuilder(column: $table.reviewed, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ImportAttachmentBatchesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ImportAttachmentBatchesTable,
    ImportAttachmentBatche,
    $$ImportAttachmentBatchesTableFilterComposer,
    $$ImportAttachmentBatchesTableOrderingComposer,
    $$ImportAttachmentBatchesTableAnnotationComposer,
    $$ImportAttachmentBatchesTableCreateCompanionBuilder,
    $$ImportAttachmentBatchesTableUpdateCompanionBuilder,
    (
      ImportAttachmentBatche,
      BaseReferences<_$AppDatabase, $ImportAttachmentBatchesTable,
          ImportAttachmentBatche>
    ),
    ImportAttachmentBatche,
    PrefetchHooks Function()> {
  $$ImportAttachmentBatchesTableTableManager(
      _$AppDatabase db, $ImportAttachmentBatchesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImportAttachmentBatchesTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$ImportAttachmentBatchesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImportAttachmentBatchesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> batchCode = const Value.absent(),
            Value<String> warehouseId = const Value.absent(),
            Value<String> movementIdsJson = const Value.absent(),
            Value<double> totalWeight = const Value.absent(),
            Value<String> driverName = const Value.absent(),
            Value<String> vehicleNumber = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> localImagePathsJson = const Value.absent(),
            Value<String> remoteImagesJson = const Value.absent(),
            Value<String> createdByName = const Value.absent(),
            Value<String?> reviewedByName = const Value.absent(),
            Value<bool> reviewed = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ImportAttachmentBatchesCompanion(
            id: id,
            batchCode: batchCode,
            warehouseId: warehouseId,
            movementIdsJson: movementIdsJson,
            totalWeight: totalWeight,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            localImagePathsJson: localImagePathsJson,
            remoteImagesJson: remoteImagesJson,
            createdByName: createdByName,
            reviewedByName: reviewedByName,
            reviewed: reviewed,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> batchCode = const Value.absent(),
            required String warehouseId,
            required String movementIdsJson,
            Value<double> totalWeight = const Value.absent(),
            Value<String> driverName = const Value.absent(),
            Value<String> vehicleNumber = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> localImagePathsJson = const Value.absent(),
            Value<String> remoteImagesJson = const Value.absent(),
            Value<String> createdByName = const Value.absent(),
            Value<String?> reviewedByName = const Value.absent(),
            Value<bool> reviewed = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ImportAttachmentBatchesCompanion.insert(
            id: id,
            batchCode: batchCode,
            warehouseId: warehouseId,
            movementIdsJson: movementIdsJson,
            totalWeight: totalWeight,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            localImagePathsJson: localImagePathsJson,
            remoteImagesJson: remoteImagesJson,
            createdByName: createdByName,
            reviewedByName: reviewedByName,
            reviewed: reviewed,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ImportAttachmentBatchesTable,
                        ImportAttachmentBatche>(table),
                    BaseReferences<_$AppDatabase, $ImportAttachmentBatchesTable,
                        ImportAttachmentBatche>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ImportAttachmentBatchesTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $ImportAttachmentBatchesTable,
        ImportAttachmentBatche,
        $$ImportAttachmentBatchesTableFilterComposer,
        $$ImportAttachmentBatchesTableOrderingComposer,
        $$ImportAttachmentBatchesTableAnnotationComposer,
        $$ImportAttachmentBatchesTableCreateCompanionBuilder,
        $$ImportAttachmentBatchesTableUpdateCompanionBuilder,
        (
          ImportAttachmentBatche,
          BaseReferences<_$AppDatabase, $ImportAttachmentBatchesTable,
              ImportAttachmentBatche>
        ),
        ImportAttachmentBatche,
        PrefetchHooks Function()>;
typedef $$WarehouseTransfersTableCreateCompanionBuilder
    = WarehouseTransfersCompanion Function({
  required String id,
  Value<String?> transferCode,
  required String sourceWarehouseId,
  required String destinationWarehouseId,
  Value<String> status,
  required String itemsJson,
  required double totalWeight,
  Value<String> driverName,
  Value<String> vehicleNumber,
  Value<String> notes,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$WarehouseTransfersTableUpdateCompanionBuilder
    = WarehouseTransfersCompanion Function({
  Value<String> id,
  Value<String?> transferCode,
  Value<String> sourceWarehouseId,
  Value<String> destinationWarehouseId,
  Value<String> status,
  Value<String> itemsJson,
  Value<double> totalWeight,
  Value<String> driverName,
  Value<String> vehicleNumber,
  Value<String> notes,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$WarehouseTransfersTableFilterComposer
    extends Composer<_$AppDatabase, $WarehouseTransfersTable> {
  $$WarehouseTransfersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get transferCode => $composableBuilder(
      column: $table.transferCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceWarehouseId => $composableBuilder(
      column: $table.sourceWarehouseId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get destinationWarehouseId => $composableBuilder(
      column: $table.destinationWarehouseId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get itemsJson => $composableBuilder(
      column: $table.itemsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get totalWeight => $composableBuilder(
      column: $table.totalWeight, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$WarehouseTransfersTableOrderingComposer
    extends Composer<_$AppDatabase, $WarehouseTransfersTable> {
  $$WarehouseTransfersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get transferCode => $composableBuilder(
      column: $table.transferCode,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceWarehouseId => $composableBuilder(
      column: $table.sourceWarehouseId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get destinationWarehouseId => $composableBuilder(
      column: $table.destinationWarehouseId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get itemsJson => $composableBuilder(
      column: $table.itemsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get totalWeight => $composableBuilder(
      column: $table.totalWeight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$WarehouseTransfersTableAnnotationComposer
    extends Composer<_$AppDatabase, $WarehouseTransfersTable> {
  $$WarehouseTransfersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get transferCode => $composableBuilder(
      column: $table.transferCode, builder: (column) => column);

  GeneratedColumn<String> get sourceWarehouseId => $composableBuilder(
      column: $table.sourceWarehouseId, builder: (column) => column);

  GeneratedColumn<String> get destinationWarehouseId => $composableBuilder(
      column: $table.destinationWarehouseId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get itemsJson =>
      $composableBuilder(column: $table.itemsJson, builder: (column) => column);

  GeneratedColumn<double> get totalWeight => $composableBuilder(
      column: $table.totalWeight, builder: (column) => column);

  GeneratedColumn<String> get driverName => $composableBuilder(
      column: $table.driverName, builder: (column) => column);

  GeneratedColumn<String> get vehicleNumber => $composableBuilder(
      column: $table.vehicleNumber, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$WarehouseTransfersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $WarehouseTransfersTable,
    WarehouseTransfer,
    $$WarehouseTransfersTableFilterComposer,
    $$WarehouseTransfersTableOrderingComposer,
    $$WarehouseTransfersTableAnnotationComposer,
    $$WarehouseTransfersTableCreateCompanionBuilder,
    $$WarehouseTransfersTableUpdateCompanionBuilder,
    (
      WarehouseTransfer,
      BaseReferences<_$AppDatabase, $WarehouseTransfersTable, WarehouseTransfer>
    ),
    WarehouseTransfer,
    PrefetchHooks Function()> {
  $$WarehouseTransfersTableTableManager(
      _$AppDatabase db, $WarehouseTransfersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WarehouseTransfersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WarehouseTransfersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WarehouseTransfersTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> transferCode = const Value.absent(),
            Value<String> sourceWarehouseId = const Value.absent(),
            Value<String> destinationWarehouseId = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> itemsJson = const Value.absent(),
            Value<double> totalWeight = const Value.absent(),
            Value<String> driverName = const Value.absent(),
            Value<String> vehicleNumber = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WarehouseTransfersCompanion(
            id: id,
            transferCode: transferCode,
            sourceWarehouseId: sourceWarehouseId,
            destinationWarehouseId: destinationWarehouseId,
            status: status,
            itemsJson: itemsJson,
            totalWeight: totalWeight,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> transferCode = const Value.absent(),
            required String sourceWarehouseId,
            required String destinationWarehouseId,
            Value<String> status = const Value.absent(),
            required String itemsJson,
            required double totalWeight,
            Value<String> driverName = const Value.absent(),
            Value<String> vehicleNumber = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WarehouseTransfersCompanion.insert(
            id: id,
            transferCode: transferCode,
            sourceWarehouseId: sourceWarehouseId,
            destinationWarehouseId: destinationWarehouseId,
            status: status,
            itemsJson: itemsJson,
            totalWeight: totalWeight,
            driverName: driverName,
            vehicleNumber: vehicleNumber,
            notes: notes,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$WarehouseTransfersTable, WarehouseTransfer>(
                        table),
                    BaseReferences<_$AppDatabase, $WarehouseTransfersTable,
                        WarehouseTransfer>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$WarehouseTransfersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $WarehouseTransfersTable,
    WarehouseTransfer,
    $$WarehouseTransfersTableFilterComposer,
    $$WarehouseTransfersTableOrderingComposer,
    $$WarehouseTransfersTableAnnotationComposer,
    $$WarehouseTransfersTableCreateCompanionBuilder,
    $$WarehouseTransfersTableUpdateCompanionBuilder,
    (
      WarehouseTransfer,
      BaseReferences<_$AppDatabase, $WarehouseTransfersTable, WarehouseTransfer>
    ),
    WarehouseTransfer,
    PrefetchHooks Function()>;
typedef $$CustomerCoilOrdersTableCreateCompanionBuilder
    = CustomerCoilOrdersCompanion Function({
  required String id,
  Value<String?> code,
  required String warehouseId,
  required String ownerName,
  Value<String> phone,
  Value<String> material,
  required double weight,
  required double thickness,
  required double width,
  Value<String> status,
  Value<String> notes,
  Value<String> outputNotes,
  Value<String> sheetsJson,
  Value<double> scrapWeight,
  Value<String> scrapNotes,
  Value<String> recipient,
  Value<String> createdByName,
  Value<DateTime?> flattenedAt,
  Value<DateTime?> deliveredAt,
  Value<DateTime?> verifiedAt,
  Value<String?> verifiedByName,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$CustomerCoilOrdersTableUpdateCompanionBuilder
    = CustomerCoilOrdersCompanion Function({
  Value<String> id,
  Value<String?> code,
  Value<String> warehouseId,
  Value<String> ownerName,
  Value<String> phone,
  Value<String> material,
  Value<double> weight,
  Value<double> thickness,
  Value<double> width,
  Value<String> status,
  Value<String> notes,
  Value<String> outputNotes,
  Value<String> sheetsJson,
  Value<double> scrapWeight,
  Value<String> scrapNotes,
  Value<String> recipient,
  Value<String> createdByName,
  Value<DateTime?> flattenedAt,
  Value<DateTime?> deliveredAt,
  Value<DateTime?> verifiedAt,
  Value<String?> verifiedByName,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$CustomerCoilOrdersTableFilterComposer
    extends Composer<_$AppDatabase, $CustomerCoilOrdersTable> {
  $$CustomerCoilOrdersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get code => $composableBuilder(
      column: $table.code, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ownerName => $composableBuilder(
      column: $table.ownerName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get thickness => $composableBuilder(
      column: $table.thickness, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get width => $composableBuilder(
      column: $table.width, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get outputNotes => $composableBuilder(
      column: $table.outputNotes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sheetsJson => $composableBuilder(
      column: $table.sheetsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get scrapWeight => $composableBuilder(
      column: $table.scrapWeight, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get scrapNotes => $composableBuilder(
      column: $table.scrapNotes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recipient => $composableBuilder(
      column: $table.recipient, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get flattenedAt => $composableBuilder(
      column: $table.flattenedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deliveredAt => $composableBuilder(
      column: $table.deliveredAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$CustomerCoilOrdersTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomerCoilOrdersTable> {
  $$CustomerCoilOrdersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get code => $composableBuilder(
      column: $table.code, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ownerName => $composableBuilder(
      column: $table.ownerName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get thickness => $composableBuilder(
      column: $table.thickness, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get width => $composableBuilder(
      column: $table.width, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get outputNotes => $composableBuilder(
      column: $table.outputNotes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sheetsJson => $composableBuilder(
      column: $table.sheetsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get scrapWeight => $composableBuilder(
      column: $table.scrapWeight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get scrapNotes => $composableBuilder(
      column: $table.scrapNotes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recipient => $composableBuilder(
      column: $table.recipient, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdByName => $composableBuilder(
      column: $table.createdByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get flattenedAt => $composableBuilder(
      column: $table.flattenedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deliveredAt => $composableBuilder(
      column: $table.deliveredAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$CustomerCoilOrdersTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomerCoilOrdersTable> {
  $$CustomerCoilOrdersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => column);

  GeneratedColumn<String> get ownerName =>
      $composableBuilder(column: $table.ownerName, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get material =>
      $composableBuilder(column: $table.material, builder: (column) => column);

  GeneratedColumn<double> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<double> get thickness =>
      $composableBuilder(column: $table.thickness, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get outputNotes => $composableBuilder(
      column: $table.outputNotes, builder: (column) => column);

  GeneratedColumn<String> get sheetsJson => $composableBuilder(
      column: $table.sheetsJson, builder: (column) => column);

  GeneratedColumn<double> get scrapWeight => $composableBuilder(
      column: $table.scrapWeight, builder: (column) => column);

  GeneratedColumn<String> get scrapNotes => $composableBuilder(
      column: $table.scrapNotes, builder: (column) => column);

  GeneratedColumn<String> get recipient =>
      $composableBuilder(column: $table.recipient, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => column);

  GeneratedColumn<DateTime> get flattenedAt => $composableBuilder(
      column: $table.flattenedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deliveredAt => $composableBuilder(
      column: $table.deliveredAt, builder: (column) => column);

  GeneratedColumn<DateTime> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => column);

  GeneratedColumn<String> get verifiedByName => $composableBuilder(
      column: $table.verifiedByName, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CustomerCoilOrdersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CustomerCoilOrdersTable,
    CustomerCoilOrder,
    $$CustomerCoilOrdersTableFilterComposer,
    $$CustomerCoilOrdersTableOrderingComposer,
    $$CustomerCoilOrdersTableAnnotationComposer,
    $$CustomerCoilOrdersTableCreateCompanionBuilder,
    $$CustomerCoilOrdersTableUpdateCompanionBuilder,
    (
      CustomerCoilOrder,
      BaseReferences<_$AppDatabase, $CustomerCoilOrdersTable, CustomerCoilOrder>
    ),
    CustomerCoilOrder,
    PrefetchHooks Function()> {
  $$CustomerCoilOrdersTableTableManager(
      _$AppDatabase db, $CustomerCoilOrdersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomerCoilOrdersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomerCoilOrdersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomerCoilOrdersTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> code = const Value.absent(),
            Value<String> warehouseId = const Value.absent(),
            Value<String> ownerName = const Value.absent(),
            Value<String> phone = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<double> weight = const Value.absent(),
            Value<double> thickness = const Value.absent(),
            Value<double> width = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> outputNotes = const Value.absent(),
            Value<String> sheetsJson = const Value.absent(),
            Value<double> scrapWeight = const Value.absent(),
            Value<String> scrapNotes = const Value.absent(),
            Value<String> recipient = const Value.absent(),
            Value<String> createdByName = const Value.absent(),
            Value<DateTime?> flattenedAt = const Value.absent(),
            Value<DateTime?> deliveredAt = const Value.absent(),
            Value<DateTime?> verifiedAt = const Value.absent(),
            Value<String?> verifiedByName = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CustomerCoilOrdersCompanion(
            id: id,
            code: code,
            warehouseId: warehouseId,
            ownerName: ownerName,
            phone: phone,
            material: material,
            weight: weight,
            thickness: thickness,
            width: width,
            status: status,
            notes: notes,
            outputNotes: outputNotes,
            sheetsJson: sheetsJson,
            scrapWeight: scrapWeight,
            scrapNotes: scrapNotes,
            recipient: recipient,
            createdByName: createdByName,
            flattenedAt: flattenedAt,
            deliveredAt: deliveredAt,
            verifiedAt: verifiedAt,
            verifiedByName: verifiedByName,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> code = const Value.absent(),
            required String warehouseId,
            required String ownerName,
            Value<String> phone = const Value.absent(),
            Value<String> material = const Value.absent(),
            required double weight,
            required double thickness,
            required double width,
            Value<String> status = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> outputNotes = const Value.absent(),
            Value<String> sheetsJson = const Value.absent(),
            Value<double> scrapWeight = const Value.absent(),
            Value<String> scrapNotes = const Value.absent(),
            Value<String> recipient = const Value.absent(),
            Value<String> createdByName = const Value.absent(),
            Value<DateTime?> flattenedAt = const Value.absent(),
            Value<DateTime?> deliveredAt = const Value.absent(),
            Value<DateTime?> verifiedAt = const Value.absent(),
            Value<String?> verifiedByName = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CustomerCoilOrdersCompanion.insert(
            id: id,
            code: code,
            warehouseId: warehouseId,
            ownerName: ownerName,
            phone: phone,
            material: material,
            weight: weight,
            thickness: thickness,
            width: width,
            status: status,
            notes: notes,
            outputNotes: outputNotes,
            sheetsJson: sheetsJson,
            scrapWeight: scrapWeight,
            scrapNotes: scrapNotes,
            recipient: recipient,
            createdByName: createdByName,
            flattenedAt: flattenedAt,
            deliveredAt: deliveredAt,
            verifiedAt: verifiedAt,
            verifiedByName: verifiedByName,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CustomerCoilOrdersTable, CustomerCoilOrder>(
                        table),
                    BaseReferences<_$AppDatabase, $CustomerCoilOrdersTable,
                        CustomerCoilOrder>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CustomerCoilOrdersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CustomerCoilOrdersTable,
    CustomerCoilOrder,
    $$CustomerCoilOrdersTableFilterComposer,
    $$CustomerCoilOrdersTableOrderingComposer,
    $$CustomerCoilOrdersTableAnnotationComposer,
    $$CustomerCoilOrdersTableCreateCompanionBuilder,
    $$CustomerCoilOrdersTableUpdateCompanionBuilder,
    (
      CustomerCoilOrder,
      BaseReferences<_$AppDatabase, $CustomerCoilOrdersTable, CustomerCoilOrder>
    ),
    CustomerCoilOrder,
    PrefetchHooks Function()>;
typedef $$RollingJobsTableCreateCompanionBuilder = RollingJobsCompanion
    Function({
  required String id,
  Value<String?> movementId,
  Value<String> qrCode,
  Value<String?> warehouseId,
  Value<String> mode,
  Value<double> consumedWeight,
  Value<double> outputWeight,
  Value<double> remainingWeight,
  Value<double> scrapWeight,
  Value<String> scrapNotes,
  Value<String> notes,
  Value<String> material,
  Value<String> materialSpec,
  Value<double> sourceWeight,
  Value<String> sheetsJson,
  Value<String> createdByName,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$RollingJobsTableUpdateCompanionBuilder = RollingJobsCompanion
    Function({
  Value<String> id,
  Value<String?> movementId,
  Value<String> qrCode,
  Value<String?> warehouseId,
  Value<String> mode,
  Value<double> consumedWeight,
  Value<double> outputWeight,
  Value<double> remainingWeight,
  Value<double> scrapWeight,
  Value<String> scrapNotes,
  Value<String> notes,
  Value<String> material,
  Value<String> materialSpec,
  Value<double> sourceWeight,
  Value<String> sheetsJson,
  Value<String> createdByName,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$RollingJobsTableFilterComposer
    extends Composer<_$AppDatabase, $RollingJobsTable> {
  $$RollingJobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get movementId => $composableBuilder(
      column: $table.movementId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get qrCode => $composableBuilder(
      column: $table.qrCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mode => $composableBuilder(
      column: $table.mode, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get consumedWeight => $composableBuilder(
      column: $table.consumedWeight,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get outputWeight => $composableBuilder(
      column: $table.outputWeight, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get remainingWeight => $composableBuilder(
      column: $table.remainingWeight,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get scrapWeight => $composableBuilder(
      column: $table.scrapWeight, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get scrapNotes => $composableBuilder(
      column: $table.scrapNotes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get sourceWeight => $composableBuilder(
      column: $table.sourceWeight, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sheetsJson => $composableBuilder(
      column: $table.sheetsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$RollingJobsTableOrderingComposer
    extends Composer<_$AppDatabase, $RollingJobsTable> {
  $$RollingJobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get movementId => $composableBuilder(
      column: $table.movementId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get qrCode => $composableBuilder(
      column: $table.qrCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mode => $composableBuilder(
      column: $table.mode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get consumedWeight => $composableBuilder(
      column: $table.consumedWeight,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get outputWeight => $composableBuilder(
      column: $table.outputWeight,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get remainingWeight => $composableBuilder(
      column: $table.remainingWeight,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get scrapWeight => $composableBuilder(
      column: $table.scrapWeight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get scrapNotes => $composableBuilder(
      column: $table.scrapNotes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get sourceWeight => $composableBuilder(
      column: $table.sourceWeight,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sheetsJson => $composableBuilder(
      column: $table.sheetsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdByName => $composableBuilder(
      column: $table.createdByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$RollingJobsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RollingJobsTable> {
  $$RollingJobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get movementId => $composableBuilder(
      column: $table.movementId, builder: (column) => column);

  GeneratedColumn<String> get qrCode =>
      $composableBuilder(column: $table.qrCode, builder: (column) => column);

  GeneratedColumn<String> get warehouseId => $composableBuilder(
      column: $table.warehouseId, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<double> get consumedWeight => $composableBuilder(
      column: $table.consumedWeight, builder: (column) => column);

  GeneratedColumn<double> get outputWeight => $composableBuilder(
      column: $table.outputWeight, builder: (column) => column);

  GeneratedColumn<double> get remainingWeight => $composableBuilder(
      column: $table.remainingWeight, builder: (column) => column);

  GeneratedColumn<double> get scrapWeight => $composableBuilder(
      column: $table.scrapWeight, builder: (column) => column);

  GeneratedColumn<String> get scrapNotes => $composableBuilder(
      column: $table.scrapNotes, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get material =>
      $composableBuilder(column: $table.material, builder: (column) => column);

  GeneratedColumn<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => column);

  GeneratedColumn<double> get sourceWeight => $composableBuilder(
      column: $table.sourceWeight, builder: (column) => column);

  GeneratedColumn<String> get sheetsJson => $composableBuilder(
      column: $table.sheetsJson, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
      column: $table.createdByName, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$RollingJobsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RollingJobsTable,
    RollingJob,
    $$RollingJobsTableFilterComposer,
    $$RollingJobsTableOrderingComposer,
    $$RollingJobsTableAnnotationComposer,
    $$RollingJobsTableCreateCompanionBuilder,
    $$RollingJobsTableUpdateCompanionBuilder,
    (RollingJob, BaseReferences<_$AppDatabase, $RollingJobsTable, RollingJob>),
    RollingJob,
    PrefetchHooks Function()> {
  $$RollingJobsTableTableManager(_$AppDatabase db, $RollingJobsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RollingJobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RollingJobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RollingJobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> movementId = const Value.absent(),
            Value<String> qrCode = const Value.absent(),
            Value<String?> warehouseId = const Value.absent(),
            Value<String> mode = const Value.absent(),
            Value<double> consumedWeight = const Value.absent(),
            Value<double> outputWeight = const Value.absent(),
            Value<double> remainingWeight = const Value.absent(),
            Value<double> scrapWeight = const Value.absent(),
            Value<String> scrapNotes = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<String> materialSpec = const Value.absent(),
            Value<double> sourceWeight = const Value.absent(),
            Value<String> sheetsJson = const Value.absent(),
            Value<String> createdByName = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RollingJobsCompanion(
            id: id,
            movementId: movementId,
            qrCode: qrCode,
            warehouseId: warehouseId,
            mode: mode,
            consumedWeight: consumedWeight,
            outputWeight: outputWeight,
            remainingWeight: remainingWeight,
            scrapWeight: scrapWeight,
            scrapNotes: scrapNotes,
            notes: notes,
            material: material,
            materialSpec: materialSpec,
            sourceWeight: sourceWeight,
            sheetsJson: sheetsJson,
            createdByName: createdByName,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> movementId = const Value.absent(),
            Value<String> qrCode = const Value.absent(),
            Value<String?> warehouseId = const Value.absent(),
            Value<String> mode = const Value.absent(),
            Value<double> consumedWeight = const Value.absent(),
            Value<double> outputWeight = const Value.absent(),
            Value<double> remainingWeight = const Value.absent(),
            Value<double> scrapWeight = const Value.absent(),
            Value<String> scrapNotes = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<String> materialSpec = const Value.absent(),
            Value<double> sourceWeight = const Value.absent(),
            Value<String> sheetsJson = const Value.absent(),
            Value<String> createdByName = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RollingJobsCompanion.insert(
            id: id,
            movementId: movementId,
            qrCode: qrCode,
            warehouseId: warehouseId,
            mode: mode,
            consumedWeight: consumedWeight,
            outputWeight: outputWeight,
            remainingWeight: remainingWeight,
            scrapWeight: scrapWeight,
            scrapNotes: scrapNotes,
            notes: notes,
            material: material,
            materialSpec: materialSpec,
            sourceWeight: sourceWeight,
            sheetsJson: sheetsJson,
            createdByName: createdByName,
            syncStatus: syncStatus,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$RollingJobsTable, RollingJob>(table),
                    BaseReferences<_$AppDatabase, $RollingJobsTable,
                        RollingJob>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$RollingJobsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $RollingJobsTable,
    RollingJob,
    $$RollingJobsTableFilterComposer,
    $$RollingJobsTableOrderingComposer,
    $$RollingJobsTableAnnotationComposer,
    $$RollingJobsTableCreateCompanionBuilder,
    $$RollingJobsTableUpdateCompanionBuilder,
    (RollingJob, BaseReferences<_$AppDatabase, $RollingJobsTable, RollingJob>),
    RollingJob,
    PrefetchHooks Function()>;
typedef $$ActiveRollingSessionsTableCreateCompanionBuilder
    = ActiveRollingSessionsCompanion Function({
  required String coilId,
  Value<String> qrCode,
  Value<String> material,
  Value<String> materialSpec,
  Value<double> availableWeight,
  Value<DateTime> startedAt,
  Value<int> rowid,
});
typedef $$ActiveRollingSessionsTableUpdateCompanionBuilder
    = ActiveRollingSessionsCompanion Function({
  Value<String> coilId,
  Value<String> qrCode,
  Value<String> material,
  Value<String> materialSpec,
  Value<double> availableWeight,
  Value<DateTime> startedAt,
  Value<int> rowid,
});

class $$ActiveRollingSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $ActiveRollingSessionsTable> {
  $$ActiveRollingSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get coilId => $composableBuilder(
      column: $table.coilId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get qrCode => $composableBuilder(
      column: $table.qrCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get availableWeight => $composableBuilder(
      column: $table.availableWeight,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));
}

class $$ActiveRollingSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ActiveRollingSessionsTable> {
  $$ActiveRollingSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get coilId => $composableBuilder(
      column: $table.coilId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get qrCode => $composableBuilder(
      column: $table.qrCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get material => $composableBuilder(
      column: $table.material, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get availableWeight => $composableBuilder(
      column: $table.availableWeight,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));
}

class $$ActiveRollingSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ActiveRollingSessionsTable> {
  $$ActiveRollingSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get coilId =>
      $composableBuilder(column: $table.coilId, builder: (column) => column);

  GeneratedColumn<String> get qrCode =>
      $composableBuilder(column: $table.qrCode, builder: (column) => column);

  GeneratedColumn<String> get material =>
      $composableBuilder(column: $table.material, builder: (column) => column);

  GeneratedColumn<String> get materialSpec => $composableBuilder(
      column: $table.materialSpec, builder: (column) => column);

  GeneratedColumn<double> get availableWeight => $composableBuilder(
      column: $table.availableWeight, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);
}

class $$ActiveRollingSessionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ActiveRollingSessionsTable,
    ActiveRollingSession,
    $$ActiveRollingSessionsTableFilterComposer,
    $$ActiveRollingSessionsTableOrderingComposer,
    $$ActiveRollingSessionsTableAnnotationComposer,
    $$ActiveRollingSessionsTableCreateCompanionBuilder,
    $$ActiveRollingSessionsTableUpdateCompanionBuilder,
    (
      ActiveRollingSession,
      BaseReferences<_$AppDatabase, $ActiveRollingSessionsTable,
          ActiveRollingSession>
    ),
    ActiveRollingSession,
    PrefetchHooks Function()> {
  $$ActiveRollingSessionsTableTableManager(
      _$AppDatabase db, $ActiveRollingSessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ActiveRollingSessionsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$ActiveRollingSessionsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ActiveRollingSessionsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> coilId = const Value.absent(),
            Value<String> qrCode = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<String> materialSpec = const Value.absent(),
            Value<double> availableWeight = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ActiveRollingSessionsCompanion(
            coilId: coilId,
            qrCode: qrCode,
            material: material,
            materialSpec: materialSpec,
            availableWeight: availableWeight,
            startedAt: startedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String coilId,
            Value<String> qrCode = const Value.absent(),
            Value<String> material = const Value.absent(),
            Value<String> materialSpec = const Value.absent(),
            Value<double> availableWeight = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ActiveRollingSessionsCompanion.insert(
            coilId: coilId,
            qrCode: qrCode,
            material: material,
            materialSpec: materialSpec,
            availableWeight: availableWeight,
            startedAt: startedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ActiveRollingSessionsTable,
                        ActiveRollingSession>(table),
                    BaseReferences<_$AppDatabase, $ActiveRollingSessionsTable,
                        ActiveRollingSession>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ActiveRollingSessionsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $ActiveRollingSessionsTable,
        ActiveRollingSession,
        $$ActiveRollingSessionsTableFilterComposer,
        $$ActiveRollingSessionsTableOrderingComposer,
        $$ActiveRollingSessionsTableAnnotationComposer,
        $$ActiveRollingSessionsTableCreateCompanionBuilder,
        $$ActiveRollingSessionsTableUpdateCompanionBuilder,
        (
          ActiveRollingSession,
          BaseReferences<_$AppDatabase, $ActiveRollingSessionsTable,
              ActiveRollingSession>
        ),
        ActiveRollingSession,
        PrefetchHooks Function()>;
typedef $$ImportPurchasePricesTableCreateCompanionBuilder
    = ImportPurchasePricesCompanion Function({
  required String id,
  required String movementId,
  Value<double> unitPrice,
  Value<double> totalCost,
  Value<String> notes,
  Value<String> pricedByName,
  Value<DateTime> pricedAt,
  Value<bool> verified,
  Value<String> syncStatus,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$ImportPurchasePricesTableUpdateCompanionBuilder
    = ImportPurchasePricesCompanion Function({
  Value<String> id,
  Value<String> movementId,
  Value<double> unitPrice,
  Value<double> totalCost,
  Value<String> notes,
  Value<String> pricedByName,
  Value<DateTime> pricedAt,
  Value<bool> verified,
  Value<String> syncStatus,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ImportPurchasePricesTableFilterComposer
    extends Composer<_$AppDatabase, $ImportPurchasePricesTable> {
  $$ImportPurchasePricesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get movementId => $composableBuilder(
      column: $table.movementId, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get unitPrice => $composableBuilder(
      column: $table.unitPrice, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get totalCost => $composableBuilder(
      column: $table.totalCost, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pricedByName => $composableBuilder(
      column: $table.pricedByName, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get pricedAt => $composableBuilder(
      column: $table.pricedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$ImportPurchasePricesTableOrderingComposer
    extends Composer<_$AppDatabase, $ImportPurchasePricesTable> {
  $$ImportPurchasePricesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get movementId => $composableBuilder(
      column: $table.movementId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get unitPrice => $composableBuilder(
      column: $table.unitPrice, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get totalCost => $composableBuilder(
      column: $table.totalCost, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pricedByName => $composableBuilder(
      column: $table.pricedByName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get pricedAt => $composableBuilder(
      column: $table.pricedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ImportPurchasePricesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImportPurchasePricesTable> {
  $$ImportPurchasePricesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get movementId => $composableBuilder(
      column: $table.movementId, builder: (column) => column);

  GeneratedColumn<double> get unitPrice =>
      $composableBuilder(column: $table.unitPrice, builder: (column) => column);

  GeneratedColumn<double> get totalCost =>
      $composableBuilder(column: $table.totalCost, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get pricedByName => $composableBuilder(
      column: $table.pricedByName, builder: (column) => column);

  GeneratedColumn<DateTime> get pricedAt =>
      $composableBuilder(column: $table.pricedAt, builder: (column) => column);

  GeneratedColumn<bool> get verified =>
      $composableBuilder(column: $table.verified, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ImportPurchasePricesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ImportPurchasePricesTable,
    ImportPurchasePrice,
    $$ImportPurchasePricesTableFilterComposer,
    $$ImportPurchasePricesTableOrderingComposer,
    $$ImportPurchasePricesTableAnnotationComposer,
    $$ImportPurchasePricesTableCreateCompanionBuilder,
    $$ImportPurchasePricesTableUpdateCompanionBuilder,
    (
      ImportPurchasePrice,
      BaseReferences<_$AppDatabase, $ImportPurchasePricesTable,
          ImportPurchasePrice>
    ),
    ImportPurchasePrice,
    PrefetchHooks Function()> {
  $$ImportPurchasePricesTableTableManager(
      _$AppDatabase db, $ImportPurchasePricesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImportPurchasePricesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImportPurchasePricesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImportPurchasePricesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> movementId = const Value.absent(),
            Value<double> unitPrice = const Value.absent(),
            Value<double> totalCost = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> pricedByName = const Value.absent(),
            Value<DateTime> pricedAt = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ImportPurchasePricesCompanion(
            id: id,
            movementId: movementId,
            unitPrice: unitPrice,
            totalCost: totalCost,
            notes: notes,
            pricedByName: pricedByName,
            pricedAt: pricedAt,
            verified: verified,
            syncStatus: syncStatus,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String movementId,
            Value<double> unitPrice = const Value.absent(),
            Value<double> totalCost = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> pricedByName = const Value.absent(),
            Value<DateTime> pricedAt = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ImportPurchasePricesCompanion.insert(
            id: id,
            movementId: movementId,
            unitPrice: unitPrice,
            totalCost: totalCost,
            notes: notes,
            pricedByName: pricedByName,
            pricedAt: pricedAt,
            verified: verified,
            syncStatus: syncStatus,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ImportPurchasePricesTable,
                        ImportPurchasePrice>(table),
                    BaseReferences<_$AppDatabase, $ImportPurchasePricesTable,
                        ImportPurchasePrice>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ImportPurchasePricesTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $ImportPurchasePricesTable,
        ImportPurchasePrice,
        $$ImportPurchasePricesTableFilterComposer,
        $$ImportPurchasePricesTableOrderingComposer,
        $$ImportPurchasePricesTableAnnotationComposer,
        $$ImportPurchasePricesTableCreateCompanionBuilder,
        $$ImportPurchasePricesTableUpdateCompanionBuilder,
        (
          ImportPurchasePrice,
          BaseReferences<_$AppDatabase, $ImportPurchasePricesTable,
              ImportPurchasePrice>
        ),
        ImportPurchasePrice,
        PrefetchHooks Function()>;
typedef $$SyncQueueTableCreateCompanionBuilder = SyncQueueCompanion Function({
  required String id,
  required String entityType,
  required String operation,
  Value<String?> rpcName,
  required String payloadJson,
  Value<String> localFilePathsJson,
  Value<String> status,
  Value<int> retryCount,
  Value<String?> lastError,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$SyncQueueTableUpdateCompanionBuilder = SyncQueueCompanion Function({
  Value<String> id,
  Value<String> entityType,
  Value<String> operation,
  Value<String?> rpcName,
  Value<String> payloadJson,
  Value<String> localFilePathsJson,
  Value<String> status,
  Value<int> retryCount,
  Value<String?> lastError,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$SyncQueueTableFilterComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get operation => $composableBuilder(
      column: $table.operation, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rpcName => $composableBuilder(
      column: $table.rpcName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localFilePathsJson => $composableBuilder(
      column: $table.localFilePathsJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastError => $composableBuilder(
      column: $table.lastError, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$SyncQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get operation => $composableBuilder(
      column: $table.operation, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rpcName => $composableBuilder(
      column: $table.rpcName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localFilePathsJson => $composableBuilder(
      column: $table.localFilePathsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastError => $composableBuilder(
      column: $table.lastError, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$SyncQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get rpcName =>
      $composableBuilder(column: $table.rpcName, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<String> get localFilePathsJson => $composableBuilder(
      column: $table.localFilePathsJson, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SyncQueueTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()> {
  $$SyncQueueTableTableManager(_$AppDatabase db, $SyncQueueTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> entityType = const Value.absent(),
            Value<String> operation = const Value.absent(),
            Value<String?> rpcName = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<String> localFilePathsJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> retryCount = const Value.absent(),
            Value<String?> lastError = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SyncQueueCompanion(
            id: id,
            entityType: entityType,
            operation: operation,
            rpcName: rpcName,
            payloadJson: payloadJson,
            localFilePathsJson: localFilePathsJson,
            status: status,
            retryCount: retryCount,
            lastError: lastError,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String entityType,
            required String operation,
            Value<String?> rpcName = const Value.absent(),
            required String payloadJson,
            Value<String> localFilePathsJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> retryCount = const Value.absent(),
            Value<String?> lastError = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SyncQueueCompanion.insert(
            id: id,
            entityType: entityType,
            operation: operation,
            rpcName: rpcName,
            payloadJson: payloadJson,
            localFilePathsJson: localFilePathsJson,
            status: status,
            retryCount: retryCount,
            lastError: lastError,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SyncQueueTable, SyncQueueData>(table),
                    BaseReferences<_$AppDatabase, $SyncQueueTable,
                        SyncQueueData>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncQueueTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()>;
typedef $$SyncMetaTableCreateCompanionBuilder = SyncMetaCompanion Function({
  required String tableKey,
  required DateTime lastSyncedAt,
  Value<int> rowid,
});
typedef $$SyncMetaTableUpdateCompanionBuilder = SyncMetaCompanion Function({
  Value<String> tableKey,
  Value<DateTime> lastSyncedAt,
  Value<int> rowid,
});

class $$SyncMetaTableFilterComposer
    extends Composer<_$AppDatabase, $SyncMetaTable> {
  $$SyncMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tableKey => $composableBuilder(
      column: $table.tableKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt, builder: (column) => ColumnFilters(column));
}

class $$SyncMetaTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncMetaTable> {
  $$SyncMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tableKey => $composableBuilder(
      column: $table.tableKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt,
      builder: (column) => ColumnOrderings(column));
}

class $$SyncMetaTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncMetaTable> {
  $$SyncMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tableKey =>
      $composableBuilder(column: $table.tableKey, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt, builder: (column) => column);
}

class $$SyncMetaTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncMetaTable,
    SyncMetaData,
    $$SyncMetaTableFilterComposer,
    $$SyncMetaTableOrderingComposer,
    $$SyncMetaTableAnnotationComposer,
    $$SyncMetaTableCreateCompanionBuilder,
    $$SyncMetaTableUpdateCompanionBuilder,
    (SyncMetaData, BaseReferences<_$AppDatabase, $SyncMetaTable, SyncMetaData>),
    SyncMetaData,
    PrefetchHooks Function()> {
  $$SyncMetaTableTableManager(_$AppDatabase db, $SyncMetaTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> tableKey = const Value.absent(),
            Value<DateTime> lastSyncedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SyncMetaCompanion(
            tableKey: tableKey,
            lastSyncedAt: lastSyncedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String tableKey,
            required DateTime lastSyncedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              SyncMetaCompanion.insert(
            tableKey: tableKey,
            lastSyncedAt: lastSyncedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SyncMetaTable, SyncMetaData>(table),
                    BaseReferences<_$AppDatabase, $SyncMetaTable, SyncMetaData>(
                        db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncMetaTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncMetaTable,
    SyncMetaData,
    $$SyncMetaTableFilterComposer,
    $$SyncMetaTableOrderingComposer,
    $$SyncMetaTableAnnotationComposer,
    $$SyncMetaTableCreateCompanionBuilder,
    $$SyncMetaTableUpdateCompanionBuilder,
    (SyncMetaData, BaseReferences<_$AppDatabase, $SyncMetaTable, SyncMetaData>),
    SyncMetaData,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$WarehousesTableTableManager get warehouses =>
      $$WarehousesTableTableManager(_db, _db.warehouses);
  $$MaterialsTableTableManager get materials =>
      $$MaterialsTableTableManager(_db, _db.materials);
  $$MaterialSpecsTableTableManager get materialSpecs =>
      $$MaterialSpecsTableTableManager(_db, _db.materialSpecs);
  $$DirectoryEntriesTableTableManager get directoryEntries =>
      $$DirectoryEntriesTableTableManager(_db, _db.directoryEntries);
  $$MovementsTableTableManager get movements =>
      $$MovementsTableTableManager(_db, _db.movements);
  $$InvoicesTableTableManager get invoices =>
      $$InvoicesTableTableManager(_db, _db.invoices);
  $$InvoiceItemsTableTableManager get invoiceItems =>
      $$InvoiceItemsTableTableManager(_db, _db.invoiceItems);
  $$ImportAttachmentBatchesTableTableManager get importAttachmentBatches =>
      $$ImportAttachmentBatchesTableTableManager(
          _db, _db.importAttachmentBatches);
  $$WarehouseTransfersTableTableManager get warehouseTransfers =>
      $$WarehouseTransfersTableTableManager(_db, _db.warehouseTransfers);
  $$CustomerCoilOrdersTableTableManager get customerCoilOrders =>
      $$CustomerCoilOrdersTableTableManager(_db, _db.customerCoilOrders);
  $$RollingJobsTableTableManager get rollingJobs =>
      $$RollingJobsTableTableManager(_db, _db.rollingJobs);
  $$ActiveRollingSessionsTableTableManager get activeRollingSessions =>
      $$ActiveRollingSessionsTableTableManager(_db, _db.activeRollingSessions);
  $$ImportPurchasePricesTableTableManager get importPurchasePrices =>
      $$ImportPurchasePricesTableTableManager(_db, _db.importPurchasePrices);
  $$SyncQueueTableTableManager get syncQueue =>
      $$SyncQueueTableTableManager(_db, _db.syncQueue);
  $$SyncMetaTableTableManager get syncMeta =>
      $$SyncMetaTableTableManager(_db, _db.syncMeta);
}
