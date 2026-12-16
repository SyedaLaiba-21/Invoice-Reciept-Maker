// lib/core/database/tables/invoice_items_table.dart
import 'package:drift/drift.dart';
import 'invoices_table.dart';

class InvoiceItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get invoiceId => integer().references(Invoices, #id)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get description => text()();
  TextColumn get unitType => text().withDefault(const Constant('unit'))();
  RealColumn get quantity => real().withDefault(const Constant(1.0))();
  IntColumn get unitPriceMinor => integer().withDefault(const Constant(0))();
  RealColumn get taxRate => real().withDefault(const Constant(0.0))();
  RealColumn get discountPercent => real().withDefault(const Constant(0.0))();
  IntColumn get lineTotalMinor => integer().withDefault(const Constant(0))();
  // Snapshot of catalog product id (nullable - can be ad-hoc)
  IntColumn get productId => integer().nullable()();
}
