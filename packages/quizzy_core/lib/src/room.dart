import 'dart:async';
import 'dart:math';

import 'data/questions.dart';
import 'game.dart';
import 'games/course.dart';
import 'games/eclair.dart';
import 'games/ordre.dart';
import 'themes.dart';

/// Un client connecté, quel que soit le transport.
class ClientConnection {
  ClientConnection(this.send);
  final void Function(Map<String, dynamic> message) send;
  Room? room;
  String? playerId;
}

class Player {
  Player(this.id, this.token, this.name, this.avatar);
  final String id;

  /// Secret du joueur : permet de reprendre sa place après une coupure.
  final String token;
  final String name;
  final int avatar;
  ClientConnection? connection;
  bool get connected => connection != null;
}

class RoomException implements Exception {
  RoomException(this.message);
  final String message;
}

class Room {
  Room(this.code, {required this.random, required this.now})
      : _deck = QuestionDeck(random);

  static const maxPlayers = 8;
  static const maxNameLength = 16;
  static const avatarCount = 8;
  static const hostGrace = Duration(seconds: 20);

  final String code;
  final Random random;
  final DateTime Function() now;
  final QuestionDeck _deck;
  final List<Player> players = [];

  String? hostId;
  GameKind kind = GameKind.eclair;
  GameLength length = GameLength.normale;
  List<QuizTheme> themes = List.of(QuizTheme.values);
  Game? game;
  List<Map<String, dynamic>>? results;
  Timer? _hostTimer;
  DateTime? emptySince;

  String get phase => results != null
      ? 'results'
      : game != null
          ? 'game'
          : 'lobby';

  Player? _byId(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  Player join(ClientConnection connection, String rawName, Object? avatar,
      String Function() newId) {
    if (phase == 'game') {
      throw RoomException('Une partie est en cours dans ce salon. '
          'Attends la fin pour entrer.');
    }
    if (players.length >= maxPlayers) {
      throw RoomException('Ce salon est complet ($maxPlayers joueurs).');
    }
    final name = cleanName(rawName);
    if (name.isEmpty) throw RoomException('Choisis un pseudo.');
    if (players.any((p) => p.name.toLowerCase() == name.toLowerCase())) {
      throw RoomException('« $name » est déjà pris dans ce salon.');
    }
    final wanted = readInt(avatar) ?? 0;
    final player = Player(newId(), newId() + newId(), name,
        _freeAvatar(wanted.abs() % avatarCount));
    players.add(player);
    hostId ??= player.id;
    _attach(player, connection);
    return player;
  }

  /// Chaque joueur garde une couleur unique pour rester lisible en jeu.
  int _freeAvatar(int wanted) {
    final used = players.map((p) => p.avatar).toSet();
    for (var i = 0; i < avatarCount; i++) {
      final candidate = (wanted + i) % avatarCount;
      if (!used.contains(candidate)) return candidate;
    }
    return wanted;
  }

  static String cleanName(String raw) {
    final name = raw.replaceAll(RegExp(r'[\x00-\x1f\s]+'), ' ').trim();
    final runes = name.runes.take(maxNameLength);
    return String.fromCharCodes(runes).trim();
  }

  Player? resume(ClientConnection connection, String token) {
    for (final p in players) {
      if (p.token == token) {
        _attach(p, connection);
        return p;
      }
    }
    return null;
  }

  void _attach(Player player, ClientConnection connection) {
    final old = player.connection;
    if (old != null && old != connection) {
      old
        ..room = null
        ..playerId = null
        ..send({'t': 'replaced'});
    }
    player.connection = connection;
    connection
      ..room = this
      ..playerId = player.id;
    emptySince = null;
    if (player.id == hostId) _hostTimer?.cancel();
  }

  /// Après l'envoi du message de bienvenue : prévient tout le monde.
  void announce(Player player) {
    game?.connectionChanged(player.id);
    broadcast();
  }

  void disconnected(ClientConnection connection) {
    final player = _byId(connection.playerId ?? '');
    if (player == null || player.connection != connection) return;
    player.connection = null;
    if (!players.any((p) => p.connected)) emptySince = now();
    if (player.id == hostId) {
      _hostTimer?.cancel();
      _hostTimer = Timer(hostGrace, () {
        final host = _byId(hostId ?? '');
        if (host == null || !host.connected) {
          _promote();
          broadcast();
        }
      });
    }
    game?.connectionChanged(player.id);
    broadcast();
  }

  void leave(String playerId) {
    final player = _byId(playerId);
    if (player == null) return;
    player.connection
      ?..room = null
      ..playerId = null;
    players.remove(player);
    if (players.isEmpty) return;
    if (playerId == hostId) _promote();
    if (phase == 'game') game!.playerLeft(playerId);
    if (!players.any((p) => p.connected)) emptySince ??= now();
    broadcast();
  }

  void _promote() {
    for (final p in players) {
      if (p.connected) {
        hostId = p.id;
        return;
      }
    }
    if (_byId(hostId ?? '') == null && players.isNotEmpty) {
      hostId = players.first.id;
    }
  }

  void _requireHost(String playerId) {
    if (playerId != hostId) {
      throw RoomException("Seul l'hôte du salon peut faire ça.");
    }
  }

  void configure(String playerId, Map<String, dynamic> m) {
    _requireHost(playerId);
    if (phase != 'lobby') return;
    kind = _named(GameKind.values, m['game']) ?? kind;
    length = _named(GameLength.values, m['length']) ?? length;
    final wanted = m['themes'];
    if (wanted is List) {
      final picked = QuizTheme.values
          .where((t) => wanted.contains(t.index))
          .toList();
      if (picked.isNotEmpty) themes = picked;
    }
    broadcast();
  }

  static T? _named<T extends Enum>(List<T> values, Object? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }

  void startGame(String playerId) {
    _requireHost(playerId);
    if (phase == 'game') return;
    if (kind == GameKind.course && themes.length < CourseGame.minThemes) {
      throw RoomException('Choisis au moins ${CourseGame.minThemes} thèmes '
          'pour la Course aux thèmes.');
    }
    results = null;
    players.removeWhere((p) => !p.connected);
    final ctx = GameContext(
      random: random,
      now: now,
      deck: _deck,
      themes: themes,
      length: length,
      isConnected: (id) => _byId(id)?.connected ?? false,
      changed: broadcast,
      finished: _finish,
    );
    final ids = [for (final p in players) p.id];
    // Au tour par tour, l'ordre de passage est tiré au sort.
    if (kind != GameKind.eclair) ids.shuffle(random);
    // Assigné avant `start()`, qui diffuse déjà l'état aux joueurs.
    final next = game = switch (kind) {
      GameKind.eclair => EclairGame(ctx, ids),
      GameKind.course => CourseGame(ctx, ids),
      GameKind.ordre => OrdreGame(ctx, ids),
    };
    next.start();
  }

  void _finish() {
    final list = game!.standings()..sort((a, b) => b.score.compareTo(a.score));
    var rank = 1;
    results = [
      for (var i = 0; i < list.length; i++)
        {
          'id': list[i].playerId,
          'name': _byId(list[i].playerId)?.name ?? '',
          'avatar': _byId(list[i].playerId)?.avatar ?? 0,
          'detail': list[i].detail,
          'rank': i > 0 && list[i].score == list[i - 1].score
              ? rank
              : rank = i + 1,
        },
    ];
    game!.dispose();
    game = null;
    broadcast();
  }

  void backToLobby(String playerId) {
    _requireHost(playerId);
    if (phase != 'results') return;
    results = null;
    broadcast();
  }

  void action(String playerId, Map<String, dynamic> action) =>
      game?.handle(playerId, action);

  void broadcast() {
    for (final p in List.of(players)) {
      p.connection?.send(stateFor(p.id));
    }
  }

  Map<String, dynamic> stateFor(String playerId) => {
        't': 'state',
        'code': code,
        'you': playerId,
        'host': hostId,
        'phase': phase,
        'players': [
          for (final p in players)
            {
              'id': p.id,
              'name': p.name,
              'avatar': p.avatar,
              'connected': p.connected,
            },
        ],
        'settings': {
          'game': kind.name,
          'length': length.name,
          'themes': [for (final t in themes) t.index],
        },
        if (game != null) 'game': game!.view(playerId),
        if (results != null) 'results': results,
      };

  void dispose() {
    _hostTimer?.cancel();
    game?.dispose();
  }
}
