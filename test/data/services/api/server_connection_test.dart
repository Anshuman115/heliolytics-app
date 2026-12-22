import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';

import '../../../support/memory_store.dart';

void main() {
  late MemoryStore store;

  setUp(() => store = MemoryStore());

  Future<ServerConnection> signedIn() async {
    final server = await ServerConnection.load(store);
    await server.signedIn(
      origin: Uri.parse('https://health.example.com'),
      serverId: 'server-a',
      token: 'hlt_1',
    );
    return server;
  }

  test('a sign-in survives a restart', () async {
    expect(
      (await ServerConnection.load(store)).status.value,
      ServerStatus.none,
    );
    await signedIn();

    final restarted = await ServerConnection.load(store);

    expect(restarted.status.value, ServerStatus.signedIn);
    expect(restarted.origin, Uri.parse('https://health.example.com'));
    expect(restarted.token, 'hlt_1');
    expect(restarted.account, 'server-a');
  });

  test('a sign-out keeps the server across a restart', () async {
    (await signedIn()).expire('hlt_1');
    await Future<void>.delayed(Duration.zero);

    final restarted = await ServerConnection.load(store);

    expect(restarted.status.value, ServerStatus.signedOut);
    expect(restarted.token, isNull);
    expect(restarted.account, 'server-a');
  });

  test('an unreadable saved connection asks for the server again', () async {
    store.data[ServerConnection.storageKey] = '{"origin":3}';

    final server = await ServerConnection.load(store);

    expect(server.status.value, ServerStatus.none);
  });
}
