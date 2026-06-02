import 'package:drift/drift.dart';

class IndexData extends Table {
  TextColumn get symbol => text()();
  TextColumn get period => text()();
  TextColumn get tradeDate => text()();
  RealColumn get open => real()();
  RealColumn get close => real()();
  RealColumn get high => real()();
  RealColumn get low => real()();
  RealColumn get volume => real()();

  @override
  Set<Column> get primaryKey => {symbol, period, tradeDate};
}
