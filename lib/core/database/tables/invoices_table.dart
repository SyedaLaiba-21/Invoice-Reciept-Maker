// lib/core/database/tables/invoices_table.dart
import 'package:drift/drift.dart';
import 'customers_table.dart';

class Invoices extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get invoiceNumber => text().unique()();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  TextColumn get customerSnapshot => text().nullable()(); // JSON snapshot
  DateTimeColumn get issueDate => dateTime()();
  DateTimeColumn get dueDate => dateTime()();
  TextColumn get currencyCode => text().withDefault(const Constant('PKR'))();
  TextColumn get currencySymbol => text().withDefault(const Constant('Rs.'))();
  IntColumn get subtotalMinor => integer().withDefault(const Constant(0))();
  IntColumn get discountMinor => integer().withDefault(const Constant(0))();
  RealColumn get discountPercent => real().withDefault(const Constant(0.0))();
  IntColumn get taxMinor => integer().withDefault(const Constant(0))();
  RealColumn get taxPercent => real().withDefault(const Constant(0.0))();
  IntColumn get totalMinor => integer().withDefault(const Constant(0))();
  IntColumn get amountPaidMinor => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get paymentTerms => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get instructions => text().nullable()();
  TextColumn get signaturePath => text().nullable()();
  IntColumn get sourceQuotationId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
