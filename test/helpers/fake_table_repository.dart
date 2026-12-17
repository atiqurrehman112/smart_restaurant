import 'dart:async';

import 'package:smart_restaurant/features/tables/data/table_repository.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';

class FakeTableRepository implements TableRepository {
  int connects = 0, validations = 0;
  final activity = <(String, bool)>[];
  bool connectedWithCart = false;
  @override
  Future<TableSessionResult> recordActivity(
    String sessionId, {
    required bool hasCart,
  }) {
    activity.add((sessionId, hasCart));
    return _result();
  }

  String? replaced;
  Object? error;
  Completer<TableSessionResult>? pending;
  TableSessionResult result = const TableSessionResult(
    status: TableSessionStatus.disconnected,
    serverNow: 0,
  );
  Future<TableSessionResult> _result() async {
    if (error != null) throw error!;
    return pending?.future ?? result;
  }

  @override
  Future<TableSessionResult> validateSession() {
    validations++;
    return _result();
  }

  @override
  Future<TableSessionResult> connect(
    String reference, {
    String? replaceSessionId,
    bool hasCart = false,
  }) {
    connectedWithCart = hasCart;
    connects++;
    replaced = replaceSessionId;
    return _result();
  }

  @override
  Future<TableSessionResult> end(String sessionId) async {
    result = const TableSessionResult(
      status: TableSessionStatus.disconnected,
      serverNow: 0,
    );
    return result;
  }

  @override
  Future<TableOverview> overview() async => const TableOverview(
    restaurant: DiningRestaurant(
      id: 'smart-restaurant-sample',
      name: 'Smart Restaurant Demo',
      active: true,
    ),
    tables: [
      RestaurantTable(
        id: 'table-01',
        restaurantId: 'smart-restaurant-sample',
        label: 'Table 01',
        capacity: 4,
        active: true,
      ),
    ],
    sessions: [],
  );
  @override
  Future<void> createTable(String label, int capacity, bool active) async {}
  @override
  Future<void> updateTable(
    RestaurantTable table,
    String label,
    int capacity,
    bool active,
  ) async {}
  @override
  Future<GeneratedTableQr> rotateQr(String tableId) async =>
      GeneratedTableQr('A' * 43, 2);
  @override
  Future<void> revoke(DiningSession session) async {}
}
