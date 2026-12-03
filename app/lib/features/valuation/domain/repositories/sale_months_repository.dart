import '../entities/sale_month.dart';

abstract interface class SaleMonthsRepository {
  /// Every month with ads, January first (accounts only).
  Future<List<SaleMonth>> months();
}
