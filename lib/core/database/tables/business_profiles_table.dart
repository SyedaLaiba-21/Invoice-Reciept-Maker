// lib/core/database/tables/business_profiles_table.dart
import 'package:drift/drift.dart';

class BusinessProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get businessName => text().withLength(min: 1, max: 200)();
  TextColumn get ownerName => text().withLength(min: 1, max: 200)();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get taxRegNumber => text().nullable()();
  TextColumn get logoPath => text().nullable()();
  TextColumn get currencyCode => text().withDefault(const Constant('PKR'))();
  TextColumn get currencySymbol => text().withDefault(const Constant('Rs.'))();
  RealColumn get defaultTaxRate => real().withDefault(const Constant(0.0))();
  TextColumn get invoicePrefix => text().withDefault(const Constant('INV-'))();
  TextColumn get quotationPrefix => text().withDefault(const Constant('QUO-'))();
  TextColumn get receiptPrefix => text().withDefault(const Constant('RCP-'))();
  IntColumn get nextInvoiceNumber => integer().withDefault(const Constant(1))();
  IntColumn get nextQuotationNumber => integer().withDefault(const Constant(1))();
  IntColumn get nextReceiptNumber => integer().withDefault(const Constant(1))();
  TextColumn get defaultPaymentTerms => text().withDefault(const Constant('Net 30'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
