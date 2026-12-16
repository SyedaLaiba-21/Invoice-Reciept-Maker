// lib/core/database/tables/quotations_table.dart
import 'package:drift/drift.dart';
import 'customers_table.dart';

class Quotations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get quotationNumber => text().unique()();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  TextColumn get customerSnapshot => text().nullable()();
  DateTimeColumn get issueDate => dateTime()();
  DateTimeColumn get validUntil => dateTime()();
  TextColumn get currencyCode => text().withDefault(const Constant('PKR'))();
  TextColumn get currencySymbol => text().withDefault(const Constant('Rs.'))();
  IntColumn get subtotalMinor => integer().withDefault(const Constant(0))();
  IntColumn get discountMinor => integer().withDefault(const Constant(0))();
  RealColumn get discountPercent => real().withDefault(const Constant(0.0))();
  IntColumn get taxMinor => integer().withDefault(const Constant(0))();
  RealColumn get taxPercent => real().withDefault(const Constant(0.0))();
  IntColumn get totalMinor => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  // draft | sent | accepted | rejected | converted | expired
  TextColumn get notes => text().nullable()();
  TextColumn get terms => text().nullable()();
  TextColumn get signaturePath => text().nullable()();
  BoolColumn get isConverted => boolean().withDefault(const Constant(false))();
  IntColumn get convertedInvoiceId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
