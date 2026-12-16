// lib/core/database/tables/quotation_items_table.dart
import 'package:drift/drift.dart';
import 'quotations_table.dart';

class QuotationItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get quotationId => integer().references(Quotations, #id)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get description => text()();
  TextColumn get unitType => text().withDefault(const Constant('unit'))();
  RealColumn get quantity => real().withDefault(const Constant(1.0))();
  IntColumn get unitPriceMinor => integer().withDefault(const Constant(0))();
  RealColumn get taxRate => real().withDefault(const Constant(0.0))();
  RealColumn get discountPercent => real().withDefault(const Constant(0.0))();
  IntColumn get lineTotalMinor => integer().withDefault(const Constant(0))();
  IntColumn get productId => integer().nullable()();
}
