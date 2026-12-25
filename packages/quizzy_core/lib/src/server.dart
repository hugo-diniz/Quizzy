import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'room.dart';
import 'room_manager.dart';

/// Expose un [RoomManager] en WebSocket sur `/ws`, et sert au besoin la
/// version web de l'application.
class QuizzyServer {
  QuizzyServer._(this._http, this._manager, this._webDir);

  static const defaultPort = 8787;
  static const _maxMessagesPerSecond = 30;

  final HttpServer _http;
  final RoomManager _manager;
  final Directory? _webDir;
  final Set<WebSocket> _sockets = {};

  int get port => _http.port;

  static Future<QuizzyServer> start({
    required RoomManager manager,
    int port = defaultPort,
    String? webDir,
  }) async {
    final http = await HttpServer.bind(InternetAddress.anyIPv4, port);
    http.autoCompress = true;
    final server = QuizzyServer._(
        http, manager, webDir == null ? null : Directory(webDir));
    http.listen(server._onRequest, onError: (Object _) {});
    return server;
  }

  Future<void> _onRequest(HttpRequest request) async {
    try {
      if (request.uri.path == '/ws') {
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          _onSocket(await WebSocketTransformer.upgrade(request));
        } else {
          await _status(request, HttpStatus.upgradeRequired);
        }
      } else if (request.uri.path == '/health') {
        request.response.write('ok');
        await request.response.close();
      } else {
        await _serveFile(request);
      }
    } catch (_) {
      // Client parti en cours de réponse : rien à réparer.
      try {
        await request.response.close();
      } catch (_) {}
    }
  }

  void _onSocket(WebSocket socket) {
    _sockets.add(socket);
    // Détecte en quelques secondes un téléphone qui a perdu le réseau.
    socket.pingInterval = const Duration(seconds: 8);
    final connection = ClientConnection((m) {
      if (socket.readyState == WebSocket.open) socket.add(jsonEncode(m));
    });
    final window = Stopwatch()..start();
    var count = 0;
    socket.listen(
      (data) {
        if (window.elapsedMilliseconds >= 1000) {
          window.reset();
          count = 0;
        }
        if (++count > _maxMessagesPerSecond) return;
        _manager.onMessage(connection, data);
      },
      onError: (Object _) {},
      onDone: () {
        _sockets.remove(socket);
        _manager.onClose(connection);
      },
    );
  }

  static const _types = {
    'html': 'text/html; charset=utf-8',
    'js': 'text/javascript; charset=utf-8',
    'mjs': 'text/javascript; charset=utf-8',
    'json': 'application/json; charset=utf-8',
    'wasm': 'application/wasm',
    'css': 'text/css; charset=utf-8',
    'png': 'image/png',
    'ico': 'image/x-icon',
    'svg': 'image/svg+xml',
    'ttf': 'font/ttf',
    'otf': 'font/otf',
  };

  Future<void> _serveFile(HttpRequest request) async {
    final root = _webDir;
    if (root == null) return _status(request, HttpStatus.notFound);
    if (request.method != 'GET' && request.method != 'HEAD') {
      return _status(request, HttpStatus.methodNotAllowed);
    }
    final segments =
        request.uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.any((s) =>
        s.startsWith('.') || s.contains('/') || s.contains(r'\'))) {
      return _status(request, HttpStatus.notFound);
    }
    final path = segments.isEmpty ? 'index.html' : segments.join('/');
    final file = File('${root.path}/$path');
    if (!await file.exists()) return _status(request, HttpStatus.notFound);

    final response = request.response;
    final modified = (await file.lastModified()).toUtc();
    final since = request.headers.ifModifiedSince;
    response.headers
      ..set(HttpHeaders.cacheControlHeader, 'no-cache')
      ..set('X-Content-Type-Options', 'nosniff')
      ..set(HttpHeaders.lastModifiedHeader, HttpDate.format(modified))
      ..set(HttpHeaders.contentTypeHeader,
          _types[path.split('.').last] ?? 'application/octet-stream');
    if (since != null && modified.difference(since).inSeconds <= 0) {
      return _status(request, HttpStatus.notModified);
    }
    if (request.method == 'GET') await response.addStream(file.openRead());
    await response.close();
  }

  Future<void> _status(HttpRequest request, int status) async {
    request.response.statusCode = status;
    await request.response.close();
  }

  Future<void> close() async {
    _manager.dispose();
    for (final s in List.of(_sockets)) {
      unawaited(s.close(WebSocketStatus.goingAway));
    }
    await _http.close(force: true);
  }
}
