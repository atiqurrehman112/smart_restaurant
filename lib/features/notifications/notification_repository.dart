import '../auth/models/auth_account.dart';
import 'notification_models.dart';

abstract class NotificationRepository {
  Stream<NotificationBatch> watch(AuthAccount account);
  Future<void> markRead(AuthAccount account, String id);
  Future<void> markAllRead(AuthAccount account);
}
