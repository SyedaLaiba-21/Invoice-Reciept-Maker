// lib/core/database/tables/products_table.dart
import 'package:drift/drift.dart';

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().nullable()();
  IntColumn get unitPriceMinor => integer().withDefault(const Constant(0))();
  RealColumn get defaultTaxRate => real().withDefault(const Constant(0.0))();
  TextColumn get unitType => text().withDefault(const Constant('unit'))();
  TextColumn get category => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
