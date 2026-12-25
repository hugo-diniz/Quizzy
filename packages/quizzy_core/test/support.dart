import 'dart:convert';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:quizzy_core/quizzy_core.dart';

/// Un faux client qui garde le dernier état reçu.
class TestClient {
  TestClient(this.manager) {
    connection = ClientConnection((m) {
      // Aller-retour JSON : garantit que tout est sérialisable.
      final decoded = jsonDecode(jsonEncode(m)) as Map<String, dynamic>;
      inbox.add(decoded);
      if (decoded['t'] == 'state') state = decoded;
      if (decoded['t'] == 'welcome') {
        token = decoded['token'] as String;
        code = decoded['code'] as String;
      }
    });
  }
  final RoomManager manager;
  late final ClientConnection connection;
  final inbox = <Map<String, dynamic>>[];
  Map<String, dynamic> state = {};
  String token = '';
  String code = '';

  void send(Map<String, dynamic> m) =>
      manager.onMessage(connection, jsonEncode(m));
  void act(String type, [Map<String, dynamic> data = const {}]) =>
      send({'t': 'action', 'type': type, ...data});
  void close() => manager.onClose(connection);

  String get id => state['you'] as String;
  Map<String, dynamic> get game => state['game'] as Map<String, dynamic>;
  String? get lastError => inbox.lastWhere((m) => m['t'] == 'error',
      orElse: () => const {})['message'] as String?;
}

void withManager(void Function(FakeAsync async, RoomManager manager) body,
    {int seed = 1}) {
  fakeAsync((async) {
    final manager = RoomManager(
      random: Random(seed),
      now: () => async.getClock(DateTime(2026)).now(),
    );
    body(async, manager);
    manager.dispose();
    async.flushTimers();
  });
}

List<TestClient> openRoom(RoomManager manager, int count) {
  final clients = [for (var i = 0; i < count; i++) TestClient(manager)];
  clients.first.send({'t': 'create', 'name': 'J0', 'avatar': 0});
  for (var i = 1; i < count; i++) {
    clients[i].send({
      't': 'join',
      'code': clients.first.code,
      'name': 'J$i',
      'avatar': 0,
    });
  }
  return clients;
}

/// Retrouve la bonne réponse dans la banque, comme un joueur imbattable.
int solve(Map<String, dynamic> question) {
  final theme = QuizTheme.values[question['theme'] as int];
  final q = questionBank[theme]!.firstWhere((q) => q.text == question['text']);
  return (question['options'] as List).indexOf(q.answer);
}
