import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:quizzy_core/quizzy_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'host/host.dart';
import 'models.dart';

/// Une erreur dont le message s'adresse directement au joueur.
class SessionException implements Exception {
  const SessionException(this.message);
  final String message;
}

/// Une place à reprendre après avoir fermé l'appli ou rechargé la page.
class SavedSeat {
  SavedSeat(this.url, this.code, this.token);
  final String url;
  final String code;
  final String token;
}

/// La connexion au salon et les préférences du joueur.
class Session extends ChangeNotifier {
  Session(this._prefs) {
    name = _prefs.getString('name') ?? '';
    avatar = _prefs.getInt('avatar') ?? 0;
    server = _prefs.getString('server') ?? _defaultServer();
    final seat = _prefs.getStringList('seat');
    if (seat != null && seat.length == 3) {
      savedSeat = SavedSeat(seat[0], seat[1], seat[2]);
    }
  }

  static const _envServer = String.fromEnvironment('QUIZZY_SERVER');
  static const _connectTimeout = Duration(seconds: 8);
  static const lanPort = 8787;

  final SharedPreferences _prefs;

  late String name;
  late int avatar;
  late String server;
  SavedSeat? savedSeat;

  RoomState? room;
  bool busy = false;
  bool reconnecting = false;

  /// Affiche un message au joueur ; branché par l'interface.
  void Function(String message)? onMessage;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  int _attempts = 0;
  LocalHost? _host;
  Completer<void>? _entering;

  bool get isLocalHost => _host != null;

  /// Sur le web, la page vient du serveur de jeu lui-même.
  static String _defaultServer() =>
      _envServer.isEmpty && kIsWeb ? Uri.base.origin : _envServer;

  Future<void> saveProfile({String? name, int? avatar}) async {
    if (name != null) {
      this.name = name;
      await _prefs.setString('name', name);
    }
    if (avatar != null) {
      this.avatar = avatar;
      notifyListeners();
      await _prefs.setInt('avatar', avatar);
    }
  }

  Future<void> saveServer(String value) async {
    server = value.trim();
    notifyListeners();
    await _prefs.setString('server', server);
  }

  /// Accepte « quizzy.exemple.fr », « https://… » ou « 192.168.1.5:8787 ».
  static String? socketUrl(String input) {
    var text = input.trim();
    if (text.isEmpty) return null;
    if (!text.contains('://')) {
      final local = RegExp(r'^(localhost|\d+\.\d+\.\d+\.\d+)(:\d+)?(/|$)');
      text = '${local.hasMatch(text) ? 'http' : 'https'}://$text';
    }
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    final secure = uri.scheme == 'https' || uri.scheme == 'wss';
    return Uri(
      scheme: secure ? 'wss' : 'ws',
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: '/ws',
    ).toString();
  }

  Json get _profile => {'name': name, 'avatar': avatar};

  Future<void> createOnWifi() => _guard(() async {
        final host = await LocalHost.start();
        _host = host;
        await _enter(host.url, {'t': 'create', ..._profile});
      });

  Future<void> createOnline() => _guard(() async {
        await _enter(_onlineUrl(), {'t': 'create', ..._profile});
      });

  /// La longueur du code dit où chercher : 7 caractères en Wi-Fi, 4 en ligne.
  Future<void> join(String rawCode) => _guard(() async {
        final code = rawCode.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
        final String url;
        if (code.length == LanCode.length) {
          final address = LanCode.decode(code);
          if (address == null) {
            throw const SessionException(
                'Ce code ne va pas. Vérifie-le sur l\'écran de l\'hôte.');
          }
          if (kIsWeb && Uri.base.scheme == 'https') {
            throw const SessionException(
                'Un navigateur ne peut pas rejoindre une partie Wi-Fi. '
                'Utilise l\'application installée.');
          }
          url = 'ws://$address:$lanPort/ws';
        } else if (code.length == 4) {
          url = _onlineUrl();
        } else {
          throw const SessionException(
              'Un code a 4 lettres (en ligne) ou 7 caractères (Wi-Fi).');
        }
        await _enter(url, {'t': 'join', 'code': code, ..._profile});
      });

  Future<void> resume() => _guard(() async {
        final seat = savedSeat!;
        try {
          await _enter(seat.url,
              {'t': 'resume', 'code': seat.code, 'token': seat.token});
        } on SessionException {
          _forgetSeat();
          rethrow;
        }
      });

  void forgetSeat() {
    _forgetSeat();
    notifyListeners();
  }

  String _onlineUrl() {
    final url = socketUrl(server);
    if (url == null) {
      throw const SessionException(
          'Indique d\'abord l\'adresse du serveur en ligne.');
    }
    return url;
  }

  Future<void> _guard(Future<void> Function() body) async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      await body();
    } on SessionException catch (e) {
      await _close();
      onMessage?.call(e.message);
    } catch (e) {
      debugPrint('Connexion impossible : $e');
      await _close();
      onMessage?.call('Connexion impossible. Vérifie le réseau et réessaie.');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _enter(String url, Json hello) async {
    final entering = _entering = Completer<void>();
    try {
      await _open(url, hello);
      await entering.future.timeout(_connectTimeout,
          onTimeout: () => throw const SessionException(
              'Le serveur ne répond pas. Réessaie dans un instant.'));
    } finally {
      _entering = null;
    }
  }

  late String _url;

  Future<void> _open(String url, Json hello) async {
    _url = url;
    final channel = WebSocketChannel.connect(Uri.parse(url));
    _channel = channel;
    await channel.ready.timeout(_connectTimeout);
    _subscription = channel.stream.listen(
      _onData,
      onError: (Object _) {},
      onDone: _onDone,
    );
    _send(hello);
  }

  void _send(Json message) => _channel?.sink.add(jsonEncode(message));

  void _onData(dynamic raw) {
    final m = jsonDecode(raw as String) as Json;
    switch (m['t']) {
      case 'welcome':
        _attempts = 0;
        reconnecting = false;
        savedSeat =
            SavedSeat(_url, m['code'] as String, m['token'] as String);
        // Une partie hébergée ici s'arrête avec l'appli : rien à reprendre.
        if (_host == null) {
          _prefs.setStringList(
              'seat', [_url, savedSeat!.code, savedSeat!.token]);
        }
        _complete();
        _keepAwake(true);
      case 'state':
        room = RoomState.of(m);
        notifyListeners();
      case 'error':
        final e = SessionException(m['message'] as String);
        _complete(e);
      case 'gone':
        const e = SessionException('Ce salon n\'existe plus.');
        if (!_complete(e)) _abandon();
      case 'replaced':
        savedSeat = null;
        onMessage?.call('Cette partie continue dans une autre fenêtre.');
        _abandon(forget: false);
    }
  }

  /// Termine l'entrée dans le salon. Renvoie `false` si on y était déjà ;
  /// une erreur est alors simplement affichée.
  bool _complete([SessionException? error]) {
    final entering = _entering;
    if (entering == null || entering.isCompleted) {
      if (error != null) onMessage?.call(error.message);
      return false;
    }
    error == null ? entering.complete() : entering.completeError(error);
    return true;
  }

  void _onDone() {
    _subscription = null;
    _channel = null;
    if (_complete(const SessionException('La connexion a été coupée.'))) return;
    if (room == null || savedSeat == null) return;
    reconnecting = true;
    notifyListeners();
    _scheduleRetry();
  }

  void _scheduleRetry() {
    _retry?.cancel();
    final seconds = _attempts < 4 ? 1 << _attempts : 10;
    _attempts++;
    _retry = Timer(Duration(seconds: seconds), () async {
      final seat = savedSeat;
      if (seat == null || room == null) return;
      try {
        await _open(seat.url,
            {'t': 'resume', 'code': seat.code, 'token': seat.token});
      } catch (_) {
        if (room != null) _scheduleRetry();
      }
    });
  }

  void configure({GameKind? kind, GameLength? length, List<QuizTheme>? themes}) =>
      _send({
        't': 'settings',
        if (kind != null) 'game': kind.name,
        if (length != null) 'length': length.name,
        if (themes != null) 'themes': [for (final t in themes) t.index],
      });

  void start() => _send({'t': 'start'});
  void backToLobby() => _send({'t': 'lobby'});
  void act(String type, [Json data = const {}]) =>
      _send({'t': 'action', 'type': type, ...data});

  Future<void> leave() async {
    _send({'t': 'leave'});
    await _abandon();
  }

  Future<void> _abandon({bool forget = true}) async {
    room = null;
    reconnecting = false;
    if (forget) _forgetSeat();
    notifyListeners();
    await _close();
  }

  void _forgetSeat() {
    savedSeat = null;
    _prefs.remove('seat');
  }

  Future<void> _close() async {
    _retry?.cancel();
    _attempts = 0;
    final subscription = _subscription;
    final channel = _channel;
    final host = _host;
    _subscription = null;
    _channel = null;
    _host = null;
    _keepAwake(false);
    unawaited(subscription?.cancel());
    unawaited(channel?.sink.close().catchError((Object _) {}));
    await host?.stop();
  }

  /// L'écran reste allumé en partie : une mise en veille coupe la connexion.
  Future<void> _keepAwake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {
      // Confort seulement : certains navigateurs le refusent.
    }
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }
}
