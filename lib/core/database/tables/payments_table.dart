// lib/core/database/tables/payments_table.dart
import 'package:drift/drift.dart';
import 'customers_table.dart';
import 'invoices_table.dart';

class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get paymentNumber => text().unique()();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  IntColumn get invoiceId => integer().nullable().references(Invoices, #id)();
  DateTimeColumn get paymentDate => dateTime()();
  IntColumn get amountMinor => integer()();
  TextColumn get method => text().withDefault(const Constant('cash'))();
  // cash | bank_transfer | jazzcash | easypaisa | other
  TextColumn get referenceNumber => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
