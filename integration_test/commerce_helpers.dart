import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:smart_restaurant/core/config/firebase_environment.dart';
import 'package:smart_restaurant/core/services/firebase_initializer.dart';

void requireLocal(FirebaseServices services) {
  const env = FirebaseEnvironment.configured;
  if (!env.isEmulator ||
      services.auth.app.options.projectId !=
          FirebaseEnvironment.demoProjectId ||
      env.host != '10.0.2.2') {
    throw StateError('Android demo emulators are required.');
  }
}

Future<String> createLocalAdmin(FirebaseServices services) async {
  requireLocal(services);
  await services.auth.signOut();
  final nonce = List.generate(
    24,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();
  final credential = await services.auth.createUserWithEmailAndPassword(
    email: 'android-commerce-$nonce@example.test',
    password: '$nonce-A7!',
  );
  // Match the provisioner's real staff profile so the UI's profile recovery
  // gate is exercised with a complete fixture, rather than bypassed.
  await credential.user!.updateDisplayName('Android staff fixture');
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse(
        'http://10.0.2.2:9099/identitytoolkit.googleapis.com/v1/projects/${FirebaseEnvironment.demoProjectId}/accounts:update',
      ),
    );
    request.headers.contentType = ContentType.json;
    request.headers.set('Authorization', 'Bearer owner');
    request.write(
      jsonEncode({
        'localId': credential.user!.uid,
        'emailVerified': true,
        'customAttributes': jsonEncode({
          'role': 'admin',
          'restaurantId': 'smart-restaurant-sample',
          'staffVersion': 1,
        }),
      }),
    );
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('Local staff fixture setup failed.');
    }
  } finally {
    client.close(force: true);
  }
  await services.auth.currentUser!.reload();
  await createLocalMembership(
    services,
    credential.user!.uid,
    'admin',
    credential.user!.email!,
  );
  return (await services.auth.currentUser!.getIdToken(true))!;
}

Future<void> staffCall(
  FirebaseServices services,
  String token,
  String function,
  Map<String, dynamic> data,
) async {
  requireLocal(services);
  if (![
    'saveMenuItem',
    'transitionOrder',
    'confirmRestaurantPayment',
    'updateWaiterRequest',
    'fulfilLoyaltyReward',
  ].contains(function)) {
    throw StateError('Unsupported local test operation.');
  }
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse(
        'http://10.0.2.2:5002/${FirebaseEnvironment.demoProjectId}/us-central1/$function',
      ),
    );
    request.headers.contentType = ContentType.json;
    request.headers.set('Authorization', 'Bearer $token');
    request.write(jsonEncode({'data': data}));
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('Local menu mutation failed.');
    }
  } finally {
    client.close(force: true);
  }
}

Future<String> localFixtureToken(
  FirebaseServices services,
  Map<String, dynamic> account,
) async {
  requireLocal(services);
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse(
        'http://10.0.2.2:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-api-key',
      ),
    );
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        'email': account['email'],
        'password': account['password'],
        'returnSecureToken': true,
      }),
    );
    final response = await request.close();
    final result = jsonDecode(
      await response.transform(utf8.decoder).join(),
    ) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw StateError('Local QA staff authentication failed.');
    }
    return result['idToken'] as String;
  } finally {
    client.close(force: true);
  }
}

Future<void> createLocalMembership(
  FirebaseServices services,
  String uid,
  String role,
  String email,
) async {
  requireLocal(services);
  final client = HttpClient();
  try {
    final request = await client.patchUrl(
      Uri.parse(
        'http://10.0.2.2:8085/v1/projects/${FirebaseEnvironment.demoProjectId}/databases/(default)/documents/staffMembers/$uid',
      ),
    );
    request.headers.contentType = ContentType.json;
    request.headers.set('Authorization', 'Bearer owner');
    request.write(
      jsonEncode({
        'fields': {
          for (final e in {
            'uid': uid,
            'role': role,
            'restaurantId': 'smart-restaurant-sample',
            'displayName': 'Android staff fixture',
            'email': email,
          }.entries)
            e.key: {'stringValue': e.value},
          'active': {'booleanValue': true},
          'protected': {'booleanValue': role == 'admin'},
          'version': {'integerValue': '1'},
        },
      }),
    );
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('Local membership fixture failed.');
    }
  } finally {
    client.close(force: true);
  }
}

Future<String> detachedLocalStaff(
  FirebaseServices services,
  String role,
) async {
  requireLocal(services);
  if (!['waiter', 'kitchen'].contains(role)) {
    throw StateError('Unsupported local fixture role.');
  }
  final nonce = List.generate(
    28,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();
  final email = 'android-$role-$nonce@example.test', password = '$nonce-A7!';
  Future<Map<String, dynamic>> post(
    String url,
    Map<String, dynamic> body, {
    bool owner = false,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse(url));
      request.headers.contentType = ContentType.json;
      if (owner) request.headers.set('Authorization', 'Bearer owner');
      request.write(jsonEncode(body));
      final response = await request.close();
      final result = jsonDecode(
        await response.transform(utf8.decoder).join(),
      ) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw StateError('Local staff fixture failed.');
      }
      return result;
    } finally {
      client.close(force: true);
    }
  }

  final created = await post(
    'http://10.0.2.2:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-api-key',
    {'email': email, 'password': password, 'returnSecureToken': true},
  );
  final uid = created['localId'] as String;
  await post(
    'http://10.0.2.2:9099/identitytoolkit.googleapis.com/v1/projects/${FirebaseEnvironment.demoProjectId}/accounts:update',
    {
      'localId': uid,
      'emailVerified': true,
      'customAttributes': jsonEncode({
        'role': role,
        'restaurantId': 'smart-restaurant-sample',
        'staffVersion': 1,
      }),
    },
    owner: true,
  );
  await createLocalMembership(services, uid, role, email);
  final signedIn = await post(
    'http://10.0.2.2:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-api-key',
    {'email': email, 'password': password, 'returnSecureToken': true},
  );
  return signedIn['idToken'] as String;
}

Future<void> deleteOwnEndedQrFixtureSession(
  FirebaseServices services,
  String tableId,
) async {
  requireLocal(services);
  final user = services.auth.currentUser!;
  if (!user.isAnonymous) {
    throw StateError('Only this test guest session may be cleaned.');
  }
  final record =
      (await services.firestore.doc('tableSessions/${user.uid}').get()).data();
  final orders = await services.firestore
      .collection('orders')
      .where('customerUid', isEqualTo: user.uid)
      .limit(1)
      .get();
  if (record?['tableId'] != tableId ||
      record?['status'] != 'ended' ||
      orders.docs.isNotEmpty) {
    throw StateError('Retaining a linked or non-test session.');
  }
  final client = HttpClient();
  try {
    final request = await client.deleteUrl(
      Uri.parse(
        'http://10.0.2.2:8085/v1/projects/${FirebaseEnvironment.demoProjectId}/databases/(default)/documents/tableSessions/${user.uid}',
      ),
    );
    request.headers.set('Authorization', 'Bearer owner');
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('Local ended session cleanup failed.');
    }
  } finally {
    client.close(force: true);
  }
}
