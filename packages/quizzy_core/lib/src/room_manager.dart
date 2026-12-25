import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'room.dart';

/// Tient la liste des salons et traite les messages des clients.
class RoomManager {
  RoomManager({Random? random, DateTime Function()? now, this.fixedCode})
      : _random = random ?? Random.secure(),
        _now = now ?? DateTime.now {
    _sweeper = Timer.periodic(const Duration(minutes: 1), (_) => sweep());
  }

  static const maxRooms = 1000;
  static const maxMessageLength = 4096;
  static const emptyRoomLifetime = Duration(minutes: 10);

  /// Partie hébergée sur un téléphone : un seul salon, au code imposé.
  final String? fixedCode;
  final Random _random;
  final DateTime Function() _now;
  final Map<String, Room> rooms = {};
  late final Timer _sweeper;

  void onMessage(ClientConnection c, Object? raw) {
    if (raw is! String || raw.length > maxMessageLength) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return;
    }
    if (decoded is! Map<String, dynamic>) return;
    try {
      _dispatch(c, decoded);
    } on RoomException catch (e) {
      c.send({'t': 'error', 'message': e.message});
    }
  }

  void _dispatch(ClientConnection c, Map<String, dynamic> m) {
    final room = c.room;
    final id = c.playerId;
    switch (m['t']) {
      case 'create' when room == null:
        final created = _create();
        try {
          _enter(c, created, m);
        } on RoomException {
          _remove(created);
          rethrow;
        }
      case 'join' when room == null:
        final target = rooms[_text(m['code']).toUpperCase()];
        if (target == null) {
          throw RoomException('Aucun salon avec ce code. Vérifie les lettres.');
        }
        _enter(c, target, m);
      case 'resume' when room == null:
        final target = rooms[_text(m['code']).toUpperCase()];
        final player = target?.resume(c, _text(m['token']));
        if (player == null) {
          c.send({'t': 'gone'});
          return;
        }
        _welcome(c, target!, player);
      case 'settings' when room != null:
        room.configure(id!, m);
      case 'start' when room != null:
        room.startGame(id!);
      case 'lobby' when room != null:
        room.backToLobby(id!);
      case 'action' when room != null:
        room.action(id!, m);
      case 'leave' when room != null:
        room.leave(id!);
        if (room.players.isEmpty) _remove(room);
    }
  }

  void onClose(ClientConnection c) => c.room?.disconnected(c);

  Room _create() {
    if (fixedCode != null && rooms.isNotEmpty) {
      throw RoomException('Un salon est déjà ouvert sur cet appareil.');
    }
    if (rooms.length >= maxRooms) {
      throw RoomException('Le serveur est plein, réessaie dans un moment.');
    }
    final code = fixedCode ?? _newCode();
    return rooms[code] = Room(code, random: _random, now: _now);
  }

  void _enter(ClientConnection c, Room room, Map<String, dynamic> m) {
    final player = room.join(c, _text(m['name']), m['avatar'], _newId);
    _welcome(c, room, player);
  }

  void _welcome(ClientConnection c, Room room, Player player) {
    c.send({'t': 'welcome', 'code': room.code, 'token': player.token});
    room.announce(player);
  }

  static String _text(Object? v) => v is String ? v : '';

  String _newCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    while (true) {
      final code = [
        for (var i = 0; i < 4; i++) letters[_random.nextInt(letters.length)],
      ].join();
      if (!rooms.containsKey(code)) return code;
    }
  }

  String _newId() => [
        for (var i = 0; i < 4; i++)
          _random.nextInt(1 << 16).toRadixString(16).padLeft(4, '0'),
      ].join();

  /// Supprime les salons que tout le monde a quittés depuis un moment.
  void sweep() {
    for (final room in List.of(rooms.values)) {
      final since = room.emptySince;
      if (since != null && _now().difference(since) >= emptyRoomLifetime) {
        _remove(room);
      }
    }
  }

  void _remove(Room room) {
    room.dispose();
    rooms.remove(room.code);
  }

  void dispose() {
    _sweeper.cancel();
    List.of(rooms.values).forEach(_remove);
  }
}
