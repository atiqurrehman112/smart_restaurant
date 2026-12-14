import '../../shared/display_time.dart';

import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';

typedef HospitalityRecord = Map<String, dynamic>;
String hospitalityKey() => List.generate(
  32,
  (_) => Random.secure().nextInt(36).toRadixString(36),
).join();
String requestLabel(String type) => switch (type) {
  'waiter' => 'Call waiter',
  'water' => 'Drinking water',
  'bill' => 'Request bill',
  _ => 'Other assistance',
};
String recordTime(dynamic value) => value is Timestamp
    ? displayTime(value.toDate())
    : 'Waiting for server timestamp';

abstract class HospitalityRepository {
  Stream<HospitalityRecord> document(String path);
  Stream<List<HospitalityRecord>> records(
    String collection,
    Map<String, dynamic> filters, {
    int limit = 50,
  });
  Future<HospitalityRecord> call(String name, HospitalityRecord data);
}

class FirebaseHospitalityRepository implements HospitalityRepository {
  FirebaseHospitalityRepository(this.firestore, this.functions);
  final FirebaseFirestore firestore;
  final FirebaseFunctions functions;
  @override
  Stream<HospitalityRecord> document(String path) =>
      firestore.doc(path).snapshots(includeMetadataChanges: true).map((doc) {
        if (doc.metadata.isFromCache) {
          throw StateError('Waiting for live server data.');
        }
        return doc.data() ?? {};
      });
  @override
  Stream<List<HospitalityRecord>> records(
    String collection,
    Map<String, dynamic> filters, {
    int limit = 50,
  }) {
    Query<HospitalityRecord> query = firestore.collection(collection);
    for (final entry in filters.entries) {
      query = query.where(entry.key, isEqualTo: entry.value);
    }
    return query
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          if (snapshot.metadata.isFromCache) {
            throw StateError('Offline. Reconnect for verified records.');
          }
          return snapshot.docs.map((d) => d.data()).toList();
        });
  }

  @override
  Future<HospitalityRecord> call(String name, HospitalityRecord data) async {
    try {
      final result = await functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
          )
          .call(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw HospitalityFailure(
        switch (e.code) {
          'failed-precondition' ||
          'invalid-argument' ||
          'already-exists' => e.message ?? 'Refresh and check your selection.',
          'permission-denied' || 'unauthenticated' => 'Use a verified eligible account with the correct restaurant access.',
          'resource-exhausted' =>
            'Too many requests. Wait a minute, then retry the same request.',
          _ => 'Confirmation unavailable. Check history and retry the same request; do not send another one.',
        },
        definitive: [
          'failed-precondition',
          'invalid-argument',
          'already-exists',
          'permission-denied',
          'unauthenticated',
        ].contains(e.code),
      );
    }
  }
}

class HospitalityFailure implements Exception {
  const HospitalityFailure(this.message, {this.definitive = false});
  final String message;
  final bool definitive;
}

class HospitalityScope extends InheritedWidget {
  const HospitalityScope({
    super.key,
    required this.repository,
    required super.child,
  });
  final HospitalityRepository? repository;
  static HospitalityRepository? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<HospitalityScope>()!
      .repository;
  @override
  bool updateShouldNotify(HospitalityScope oldWidget) =>
      repository != oldWidget.repository;
}

class HospitalityRecords extends StatefulWidget {
  const HospitalityRecords({
    super.key,
    required this.collection,
    required this.filters,
    required this.builder,
    this.limit = 50,
  });
  final String collection;
  final Map<String, dynamic> filters;
  final int limit;
  final Widget Function(List<HospitalityRecord>) builder;
  @override
  State<HospitalityRecords> createState() => _HospitalityRecordsState();
}

class _HospitalityRecordsState extends State<HospitalityRecords> {
  Stream<List<HospitalityRecord>>? _stream;
  String? _signature;
  void _load() =>
      _stream = HospitalityScope.of(context)
          ?.records(widget.collection, widget.filters, limit: widget.limit);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configure();
  }

  @override
  void didUpdateWidget(HospitalityRecords oldWidget) {
    super.didUpdateWidget(oldWidget);
    _configure();
  }

  void _configure() {
    final signature = '${widget.collection}:${widget.filters}:${widget.limit}';
    if (signature != _signature) {
      _signature = signature;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<HospitalityRecord>>(
    stream: _stream,
    builder: (context, snapshot) {
      if (_stream == null || snapshot.hasError) {
        return Column(
          children: [
            const Text(
              'Live records unavailable or offline. Reconnect and retry.',
            ),
            TextButton(
              onPressed: () => setState(_load),
              child: const Text('Retry records'),
            ),
          ],
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      return widget.builder(snapshot.data!);
    },
  );
}

class HospitalityDocument extends StatefulWidget {
  const HospitalityDocument({
    super.key,
    required this.path,
    required this.builder,
  });
  final String path;
  final Widget Function(HospitalityRecord) builder;
  @override
  State<HospitalityDocument> createState() => _HospitalityDocumentState();
}

class _HospitalityDocumentState extends State<HospitalityDocument> {
  Stream<HospitalityRecord>? _stream;
  void _load() => _stream = HospitalityScope.of(context)?.document(widget.path);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream ??= HospitalityScope.of(context)?.document(widget.path);
  }

  @override
  void didUpdateWidget(HospitalityDocument oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _load();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<HospitalityRecord>(
    stream: _stream,
    builder: (context, snapshot) {
      if (_stream == null || snapshot.hasError) {
        return Column(
          children: [
            const Text('Live data unavailable or offline.'),
            TextButton(
              onPressed: () => setState(_load),
              child: const Text('Retry data'),
            ),
          ],
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return widget.builder(snapshot.data!);
    },
  );
}

class HospitalityFrame extends StatelessWidget {
  const HospitalityFrame({
    super.key,
    required this.title,
    required this.child,
    this.embedded = false,
  });
  final String title;
  final Widget child;
  final bool embedded;
  @override
  Widget build(BuildContext context) {
    if (embedded) return child;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: child,
          ),
        ),
      ),
    );
  }
}

Future<bool> confirmHospitality(
  BuildContext context,
  String title,
  String message,
) async {
  var answered = false;
  void finish(BuildContext dialogContext, bool result) {
    if (answered) return;
    answered = true;
    Navigator.of(dialogContext).pop(result);
  }

  final route = DialogRoute<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => finish(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => finish(dialogContext, true),
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
  final result = await Navigator.of(context).push(route);
  await route.completed;
  return result ?? false;
}
