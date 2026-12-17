import '../models/table_models.dart';

abstract class TableRepository {
  Future<TableSessionResult> validateSession();
  Future<TableSessionResult> recordActivity(
    String sessionId, {
    required bool hasCart,
  });
  Future<TableSessionResult> connect(
    String reference, {
    String? replaceSessionId,
    bool hasCart = false,
  });
  Future<TableSessionResult> end(String sessionId);
  Future<TableOverview> overview();
  Future<void> createTable(String label, int capacity, bool active);
  Future<void> updateTable(
    RestaurantTable table,
    String label,
    int capacity,
    bool active,
  );
  Future<GeneratedTableQr> rotateQr(String tableId);
  Future<void> revoke(DiningSession session);
}
