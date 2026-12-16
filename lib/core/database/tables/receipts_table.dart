// lib/core/database/tables/receipts_table.dart
import 'package:drift/drift.dart';
import 'customers_table.dart';
import 'payments_table.dart';

class Receipts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get receiptNumber => text().unique()();
  IntColumn get paymentId => integer().references(Payments, #id)();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  DateTimeColumn get receiptDate => dateTime()();
  IntColumn get amountMinor => integer()();
  IntColumn get remainingBalanceMinor => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
