import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../auth/models/auth_account.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

class FirebaseNotificationRepository implements NotificationRepository {
  FirebaseNotificationRepository(this.firestore);
  final FirebaseFirestore firestore;

  @override
  Stream<NotificationBatch> watch(AuthAccount account) {
    late StreamController<NotificationBatch> output;
    final subscriptions = <StreamSubscription<dynamic>>[];
    final receiptSubscriptions = <StreamSubscription<dynamic>>[];
    List<OrderNotification>? items;
    DateTime? readThrough;
    final reads = <String>{};
    bool feedOffline = true, stateOffline = true, stateReady = false;
    final receiptReady = <int, bool>{}, receiptOffline = <int, bool>{};
    var revision = 0;
    var cancelled = false, rebuilding = false;
    Future<void> updates = Future.value();
    void emit() {
      if (cancelled ||
          rebuilding ||
          items == null ||
          !stateReady ||
          receiptReady.values.any((ready) => !ready)) {
        return;
      }
      output.add(
        NotificationBatch(
          items: List.unmodifiable(items!),
          readIds: Set.unmodifiable(reads),
          readThrough: readThrough,
          offline:
              feedOffline ||
              stateOffline ||
              receiptOffline.values.any((v) => v),
        ),
      );
    }

    void failed(Object error, StackTrace stack) {
      if (cancelled) return;
      cancelled = true;
      revision++;
      output.addError(error, stack);
      // A failed component invalidates the whole composite snapshot. Remaining
      // listeners must never republish older data after permission is lost.
      unawaited(output.close());
    }

    final state = firestore.collection('notificationState').doc(account.uid);
    final query = account.role == AppRole.customer
        ? firestore
              .collection('notifications')
              .where('recipientUid', isEqualTo: account.uid)
        : firestore
              .collection('restaurantNotifications')
              .where('restaurantId', isEqualTo: account.restaurantId)
              .where('recipientRole', isEqualTo: account.role!.name);
    output = StreamController<NotificationBatch>(
      onListen: () {
        subscriptions.add(
          state.snapshots(includeMetadataChanges: true).listen((doc) {
            readThrough = doc.data()?['scope'] == notificationScope(account)
                ? notificationDate(doc.data()?['readThrough'])
                : null;
            stateReady = true;
            stateOffline = doc.metadata.isFromCache;
            emit();
          }, onError: failed),
        );
        subscriptions.add(
          query
              .orderBy('createdAt', descending: true)
              .limit(50)
              .snapshots(includeMetadataChanges: true)
              .listen((snapshot) {
                updates = updates
                    .then((_) async {
                      if (cancelled) return;
                      // A metadata-only event should not restart the receipt listeners.
                      final next = snapshot.docs
                          .map((doc) => OrderNotification(doc.id, doc.data()))
                          .toList();
                      final same =
                          items != null &&
                          items!.map((v) => v.id).join(',') ==
                              next.map((v) => v.id).join(',');
                      items = next;
                      feedOffline = snapshot.metadata.isFromCache;
                      if (same) {
                        emit();
                        return;
                      }
                      rebuilding = true;
                      final mine = ++revision;
                      for (final sub in receiptSubscriptions) {
                        await sub.cancel();
                      }
                      receiptSubscriptions.clear();
                      if (cancelled || mine != revision) return;
                      reads.clear();
                      receiptReady.clear();
                      receiptOffline.clear();
                      // Firestore supports at most 30 comparison values per `in` filter.
                      for (var start = 0; start < next.length; start += 30) {
                        final group = start ~/ 30;
                        final ids = next
                            .skip(start)
                            .take(30)
                            .map((v) => v.id)
                            .toList();
                        receiptReady[group] = false;
                        receiptOffline[group] = true;
                        receiptSubscriptions.add(
                          state
                              .collection('reads')
                              .where(FieldPath.documentId, whereIn: ids)
                              .limit(30)
                              .snapshots(includeMetadataChanges: true)
                              .listen((receipts) {
                                if (cancelled || mine != revision) return;
                                reads.removeAll(ids);
                                reads.addAll(
                                  receipts.docs
                                      .where((d) => d.data()['readAt'] != null)
                                      .map((d) => d.id),
                                );
                                receiptReady[group] = true;
                                receiptOffline[group] =
                                    receipts.metadata.isFromCache;
                                emit();
                              }, onError: failed),
                        );
                      }
                      rebuilding = false;
                      emit();
                    })
                    .catchError(failed);
              }, onError: failed),
        );
      },
      onCancel: () async {
        cancelled = true;
        revision++;
        await Future.wait(
          [...subscriptions, ...receiptSubscriptions].map((s) => s.cancel()),
        );
      },
    );
    return output.stream;
  }

  @override
  Future<void> markRead(AuthAccount account, String id) => firestore
      .doc('notificationState/${account.uid}/reads/$id')
      .set({'readAt': FieldValue.serverTimestamp()});
  @override
  Future<void> markAllRead(AuthAccount account) =>
      firestore.doc('notificationState/${account.uid}').set({
        'scope': notificationScope(account),
        'readThrough': FieldValue.serverTimestamp(),
      });
}
