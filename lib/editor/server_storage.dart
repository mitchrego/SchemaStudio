import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Default Targetprocess instance; override with the TP_BASE_URL environment
/// variable.
const String defaultServerUrl =
    'https://regoconsultingpartnerppmpoc.tpondemand.com';

/// A failed server call, with a message that is safe to show (it never
/// contains the access token).
class ServerStorageException implements Exception {
  ServerStorageException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// The token was rejected or lacks permission.
  bool get unauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

/// A diagram read back from the server.
class ServerDiagram {
  const ServerDiagram({required this.key, required this.json, this.png});

  final String key;

  /// The diagram file text, as written by [encodeDiagram].
  final String json;

  /// The exported image, when one was saved with it.
  final Uint8List? png;
}

/// Stores diagrams in the Targetprocess "Client Storage" REST API
/// (`/storage/v1/{group}/{key}`): one storage per diagram, private to the
/// token's owner, holding the diagram JSON and optionally a base64 PNG.
class ServerStorage {
  ServerStorage({
    required String baseUrl,
    required this.token,
    this.group = 'SchemaStudio',
  }) : baseUri = _checkedBase(baseUrl);

  final Uri baseUri;
  final String token;
  final String group;

  /// Largest PNG (bytes) saved along with the JSON; bigger images are skipped
  /// (the diagram itself can always redraw them). The API documents no limit,
  /// so this is a cautious guess.
  static const int maxPngBytes = 2 * 1024 * 1024;

  static const Duration _timeout = Duration(seconds: 30);

  /// The token is only ever sent over HTTPS (or to this machine, for tests).
  static Uri _checkedBase(String url) {
    final u = Uri.parse(url.trim().replaceAll(RegExp(r'/+$'), ''));
    final local = u.host == 'localhost' || u.host == '127.0.0.1';
    if (u.host.isEmpty ||
        !(u.scheme == 'https' || (local && u.scheme == 'http'))) {
      throw ServerStorageException(
        'The server address must be an https:// URL.',
      );
    }
    return u;
  }

  /// Storage key for a diagram name: letters, digits, `-` and `_` only.
  static String keyFor(String name) {
    var k = name.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-');
    k = k.replaceAll(RegExp(r'^-+|-+$'), '');
    if (k.length > 100) k = k.substring(0, 100);
    return k.isEmpty ? 'diagram' : k;
  }

  Uri _uri(String path, [Map<String, String>? query]) => baseUri.replace(
    path: '${baseUri.path}/storage/v1/$group$path',
    queryParameters: query,
  );

  /// Saves [json] (and [png], if present and small enough) under [key].
  /// Returns false when the PNG was left out for being too large.
  Future<bool> save(String key, String json, {Uint8List? png}) async {
    final withPng = png != null && png.length <= maxPngBytes;
    await _request(
      'POST',
      _uri('/${Uri.encodeComponent(key)}'),
      body: {
        'scope': 'Private',
        'publicData': {
          'diagram': json,
          // null removes a PNG left over from an earlier save
          'png': withPng ? base64Encode(png) : null,
        },
      },
    );
    return png == null || withPng;
  }

  /// Keys of the saved diagrams, sorted.
  Future<List<String>> list() async {
    try {
      final res = await _request('GET', _uri('', {'take': '200'}));
      final items = res is Map ? res['items'] : null;
      final keys = <String>[
        if (items is List)
          for (final i in items)
            if (i is Map && i['key'] is String) i['key'] as String,
      ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return keys;
    } on ServerStorageException catch (e) {
      if (e.statusCode == 404) return const []; // nothing saved yet
      rethrow;
    }
  }

  Future<ServerDiagram> load(String key) async {
    final res = await _request('GET', _uri('/${Uri.encodeComponent(key)}'));
    final data = res is Map ? res['publicData'] : null;
    final json = data is Map ? data['diagram'] : null;
    if (json is! String) {
      throw ServerStorageException('"$key" holds no diagram.');
    }
    Uint8List? png;
    final p = data is Map ? data['png'] : null;
    if (p is String && p.isNotEmpty) {
      try {
        png = base64Decode(p);
      } on FormatException {
        png = null; // a damaged image should not block opening the diagram
      }
    }
    return ServerDiagram(key: key, json: json, png: png);
  }

  Future<Object?> _request(String method, Uri uri, {Object? body}) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.openUrl(method, uri).timeout(_timeout);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
        ..set(HttpHeaders.acceptHeader, 'application/json');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(_timeout);
      final text = await res.transform(utf8.decoder).join().timeout(_timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ServerStorageException(
          _describe(
            res.statusCode,
            text,
            res.headers.value(HttpHeaders.wwwAuthenticateHeader),
          ),
          statusCode: res.statusCode,
        );
      }
      if (text.trim().isEmpty) return null;
      try {
        return jsonDecode(text);
      } on FormatException {
        throw ServerStorageException('The server sent an unreadable reply.');
      }
    } on SocketException catch (e) {
      throw ServerStorageException('Could not reach the server: ${e.message}');
    } on HandshakeException {
      throw ServerStorageException('Secure connection to the server failed.');
    } on TimeoutException {
      throw ServerStorageException('The server did not answer in time.');
    } finally {
      client.close(force: true);
    }
  }

  String _describe(int code, String body, String? wwwAuthenticate) {
    // Whatever the server says, with the token blanked out should it be
    // echoed back, and kept short.
    var detail = body.trim().replaceAll(token, '***');
    if (detail.length > 200) detail = '${detail.substring(0, 200)}...';
    switch (code) {
      case 401:
      case 403:
        final why = [
          if (detail.isNotEmpty) detail,
          if (wwwAuthenticate != null) 'WWW-Authenticate: $wwwAuthenticate',
        ].join(' | ').replaceAll(token, '***');
        return 'The server rejected the access token ($code)'
            '${why.isEmpty ? '.' : ': $why'}';
      case 404:
        return 'Not found on the server (404).';
      case 413:
        return 'The server says the data is too large (413).';
    }
    return detail.isEmpty
        ? 'The server returned error $code.'
        : 'The server returned error $code: $detail';
  }
}
