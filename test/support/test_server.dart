import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/server_sign_in.dart';

/// The token a [testServer] signs requests in with.
const String testToken = 'hlt_test';

/// A signed-in server for tests that build an API service.
ServerConnection testServer({
  String url = 'https://example.test',
  String serverId = 'server-a',
  String token = testToken,
}) =>
    ServerConnection(origin: Uri.parse(url), serverId: serverId, token: token);

/// A sign-in without a network: it finds a server at `health.example.com`
/// only, and takes only [password].
class FakeServerSignIn extends ServerSignIn {
  FakeServerSignIn(super.server) : super(deviceName: () async => 'Test phone');

  static const String password = 'correct horse battery';

  @override
  Future<Uri> check(String address) async {
    if (!address.contains('health.example.com')) {
      throw const ServerSignInException('No answer from this address.');
    }
    return Uri.parse('https://health.example.com');
  }

  @override
  Future<void> signIn(Uri origin, String password) async {
    if (password != FakeServerSignIn.password) {
      throw const ServerSignInException('Wrong password.');
    }
    await server.signedIn(
      origin: origin,
      serverId: 'server-a',
      token: 'hlt_new',
    );
  }
}
