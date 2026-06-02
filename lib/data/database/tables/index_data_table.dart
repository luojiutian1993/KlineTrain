import 'package:drift/drift.dart';

class IndexData extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get symbol => text()();
  TextColumn get marketCode => text()();
  TextColumn get indexType => text()();
  TextColumn get period => text()();
  TextColumn get tradeDate => text()();
  RealColumn get open => real()();
  RealColumn get close => real()();
  RealColumn get high => real()();
  RealColumn get low => real()();
  RealColumn get volume => real().nullable()();
  RealColumn get amount => real().nullable()();
  RealColumn get prevClose => real().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
        {symbol, period, tradeDate}
      ];
}
