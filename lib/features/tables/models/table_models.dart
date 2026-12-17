enum TableSessionStatus {
  disconnected,
  active,
  expired,
  revoked,
  inactive,
  unavailable,
}

class DiningRestaurant {
  const DiningRestaurant({
    required this.id,
    required this.name,
    required this.active,
  });
  final String id;
  final String name;
  final bool active;
  factory DiningRestaurant.fromMap(Map<String, dynamic> map) =>
      DiningRestaurant(
        id: map['id'] as String,
        name: map['name'] as String,
        active: map['active'] as bool,
      );
}

class RestaurantTable {
  const RestaurantTable({
    required this.id,
    required this.restaurantId,
    required this.label,
    required this.capacity,
    required this.active,
    this.version = 1,
    this.hasQr = false,
    this.activeSessions = 0,
    this.openOrders = 0,
  });
  final String id;
  final String restaurantId;
  final String label;
  final int capacity;
  final bool active;
  final int version;
  final bool hasQr;
  final int activeSessions, openOrders;
  bool get occupied => activeSessions > 0 || openOrders > 0;
  factory RestaurantTable.fromMap(Map<String, dynamic> map) => RestaurantTable(
    id: map['id'] as String,
    restaurantId: map['restaurantId'] as String,
    label: map['label'] as String,
    capacity: (map['capacity'] as num).toInt(),
    active: map['active'] as bool,
    version: (map['version'] as num).toInt(),
    hasQr: map['hasQr'] as bool,
    openOrders: (map['openOrders'] as num?)?.toInt() ?? 0,
    activeSessions: (map['activeSessions'] as num).toInt(),
  );
}

class DiningSession {
  const DiningSession({
    required this.sessionId,
    required this.uid,
    required this.restaurantId,
    required this.restaurantName,
    required this.tableId,
    required this.tableLabel,
    required this.expiresAt,
    this.validUntil,
  });
  final String sessionId;
  final String uid;
  final String restaurantId;
  final String restaurantName;
  final String tableId;
  final String tableLabel;
  final DateTime expiresAt;
  final DateTime? validUntil;
  DateTime get deadline => validUntil ?? expiresAt;
  factory DiningSession.fromMap(Map<String, dynamic> map) => DiningSession(
    sessionId: map['sessionId'] as String,
    uid: map['uid'] as String,
    restaurantId: map['restaurantId'] as String,
    restaurantName: map['restaurantName'] as String,
    tableId: map['tableId'] as String,
    tableLabel: map['tableLabel'] as String,
    validUntil: map['validUntil'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['validUntil'] as num).toInt(),
            isUtc: true,
          ),
    expiresAt: DateTime.fromMillisecondsSinceEpoch(
      (map['expiresAt'] as num).toInt(),
      isUtc: true,
    ),
  );
}

class TableSessionResult {
  const TableSessionResult({
    required this.status,
    required this.serverNow,
    this.session,
  });
  final TableSessionStatus status;
  final int serverNow;
  final DiningSession? session;
  factory TableSessionResult.fromMap(Map<String, dynamic> map) =>
      TableSessionResult(
        status:
            TableSessionStatus.values
                .where((value) => value.name == map['status'])
                .firstOrNull ??
            TableSessionStatus.unavailable,
        serverNow: (map['serverNow'] as num).toInt(),
        session: map['session'] == null
            ? null
            : DiningSession.fromMap(
                Map<String, dynamic>.from(map['session'] as Map),
              ),
      );
}

class TableOverview {
  const TableOverview({
    required this.restaurant,
    required this.tables,
    required this.sessions,
  });
  final DiningRestaurant restaurant;
  final List<RestaurantTable> tables;
  final List<DiningSession> sessions;
  factory TableOverview.fromMap(Map<String, dynamic> map) => TableOverview(
    restaurant: DiningRestaurant.fromMap(
      Map<String, dynamic>.from(map['restaurant'] as Map),
    ),
    tables: (map['tables'] as List)
        .map(
          (item) =>
              RestaurantTable.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList(),
    sessions: (map['sessions'] as List)
        .map(
          (item) =>
              DiningSession.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList(),
  );
}

// Protected server records. Ordinary clients never read these collections.
class TableQrReference {
  const TableQrReference({
    required this.restaurantId,
    required this.tableId,
    required this.version,
    required this.active,
  });
  final String restaurantId;
  final String tableId;
  final int version;
  final bool active;
}

class TableAuditLog {
  const TableAuditLog({
    required this.actorUid,
    required this.restaurantId,
    required this.action,
    required this.createdAt,
  });
  final String actorUid;
  final String restaurantId;
  final String action;
  final DateTime createdAt;
}

class GeneratedTableQr {
  const GeneratedTableQr(this.reference, this.version);
  final String reference;
  final int version;
}

class TableOperationException implements Exception {
  const TableOperationException(this.message, {this.switchRequired, this.code});
  final String message;
  final String? code;
  final TableSessionResult? switchRequired;
}
