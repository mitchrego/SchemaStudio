import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:schema_studio/editor/server_storage.dart';

/// A throwaway local server standing in for Targetprocess.
class _Fake {
  late final HttpServer server;
  final requests =
      <
        ({String method, String path, Map<String, dynamic>? body, String? auth})
      >[];
  int status = 200;
  Object? reply;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final text = await utf8.decoder.bind(req).join();
      requests.add((
        method: req.method,
        path: req.uri.toString(),
        body: text.isEmpty ? null : jsonDecode(text) as Map<String, dynamic>,
        auth: req.headers.value(HttpHeaders.authorizationHeader),
      ));
      req.response.statusCode = status;
      req.response.headers.contentType = ContentType.json;
      req.response.write(reply == null ? '' : jsonEncode(reply));
      await req.response.close();
    });
  }

  String get url => 'http://127.0.0.1:${server.port}';
  Future<void> stop() => server.close(force: true);
}

void main() {
  const token = 'not-a-real-token';
  late _Fake fake;
  late ServerStorage storage;

  setUp(() async {
    fake = _Fake();
    await fake.start();
    storage = ServerStorage(baseUrl: fake.url, token: token);
  });
  tearDown(() => fake.stop());

  test(
    'save posts a private storage with the diagram and a base64 image',
    () async {
      final png = Uint8List.fromList([1, 2, 3, 4]);
      final withPng = await storage.save('My-Diagram', '{"a":1}', png: png);
      expect(withPng, isTrue);
      final r = fake.requests.single;
      expect(r.method, 'POST');
      expect(r.path, '/storage/v1/SchemaStudio/My-Diagram');
      expect(r.auth, 'Bearer $token');
      expect(r.body!['scope'], 'Private');
      final data = r.body!['publicData'] as Map<String, dynamic>;
      expect(data['diagram'], '{"a":1}');
      expect(base64Decode(data['png'] as String), png);
    },
  );

  test('an oversized image is left out and the old one cleared', () async {
    final big = Uint8List(ServerStorage.maxPngBytes + 1);
    final withPng = await storage.save('d', '{}', png: big);
    expect(withPng, isFalse);
    final data =
        fake.requests.single.body!['publicData'] as Map<String, dynamic>;
    expect(data.containsKey('png'), isTrue);
    expect(data['png'], isNull);
  });

  test('list returns sorted keys; 404 means nothing saved yet', () async {
    fake.reply = {
      'items': [
        {'key': 'b'},
        {'key': 'A'},
        {'nokey': 1},
      ],
    };
    expect(await storage.list(), ['A', 'b']);
    fake.status = 404;
    expect(await storage.list(), isEmpty);
  });

  test('load reads the diagram and image back', () async {
    fake.reply = {
      'key': 'k',
      'publicData': {
        'diagram': '{"x":2}',
        'png': base64Encode([9, 8]),
      },
    };
    final d = await storage.load('k');
    expect(d.json, '{"x":2}');
    expect(d.png, [9, 8]);
    fake.reply = {'key': 'k', 'publicData': {}};
    expect(storage.load('k'), throwsA(isA<ServerStorageException>()));
  });

  test('a rejected token is reported and never echoed', () async {
    fake.status = 401;
    fake.reply = {'error': 'bad token $token'};
    try {
      await storage.list();
      fail('expected an exception');
    } on ServerStorageException catch (e) {
      expect(e.unauthorized, isTrue);
      expect(e.message, isNot(contains(token)));
    }
    fake.status = 500;
    try {
      await storage.load('k');
      fail('expected an exception');
    } on ServerStorageException catch (e) {
      expect(e.message, isNot(contains(token)));
      expect(e.message, contains('500'));
    }
  });

  test('the token is only sent over https', () {
    expect(
      () => ServerStorage(baseUrl: 'http://example.com', token: token),
      throwsA(isA<ServerStorageException>()),
    );
    expect(
      ServerStorage(baseUrl: 'https://example.com/', token: token).baseUri.host,
      'example.com',
    );
  });

  test('keys are made safe for the URL', () {
    expect(ServerStorage.keyFor(' Budget / Q1 "plan" '), 'Budget-Q1-plan');
    expect(ServerStorage.keyFor('///'), 'diagram');
  });
}
