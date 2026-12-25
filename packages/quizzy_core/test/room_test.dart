import 'package:quizzy_core/quizzy_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('créer, rejoindre, couleurs uniques', () {
    withManager((async, manager) {
      final c = openRoom(manager, 3);
      expect(c[0].code, hasLength(4));
      final players = c[2].state['players'] as List;
      expect(players, hasLength(3));
      expect({for (final p in players) (p as Map)['avatar']}, hasLength(3));
      expect(c[2].state['host'], c[0].id);
    });
  });

  test('refuse code inconnu, pseudo pris, salon plein', () {
    withManager((async, manager) {
      final c = openRoom(manager, 8);
      final x = TestClient(manager)
        ..send({'t': 'join', 'code': 'ZZZ', 'name': 'X'});
      expect(x.lastError, contains('Aucun salon'));
      x.send({'t': 'join', 'code': c[0].code, 'name': 'X'});
      expect(x.lastError, contains('complet'));
      c[7].send({'t': 'leave'});
      x.send({'t': 'join', 'code': c[0].code, 'name': 'j1'});
      expect(x.lastError, contains('déjà pris'));
      x.send({'t': 'join', 'code': c[0].code.toLowerCase(), 'name': 'X'});
      expect(x.state['phase'], 'lobby');
    });
  });

  test('ignore les messages mal formés', () {
    withManager((async, manager) {
      final c = openRoom(manager, 1).single;
      for (final raw in ['', '[]', '{', '{"t":5}', 'x' * 9000]) {
        manager.onMessage(c.connection, raw);
      }
      manager.onMessage(c.connection, [1, 2]);
      c.send({'t': 'settings', 'game': 4, 'themes': ['a', 99], 'length': null});
      c.send({'t': 'start'});
      c.act('answer', {'choice': 'zero'});
      expect(c.state['phase'], 'game');
    });
  });

  test('seul l\'hôte règle et lance', () {
    withManager((async, manager) {
      final c = openRoom(manager, 2);
      c[1].send({'t': 'start'});
      expect(c[1].lastError, contains('hôte'));
      expect(c[0].state['phase'], 'lobby');
      c[0].send({'t': 'settings', 'game': 'course', 'themes': [0, 1]});
      c[0].send({'t': 'start'});
      expect(c[0].lastError, contains('au moins 3 thèmes'));
    });
  });

  test('un joueur coupé reprend sa place et son score', () {
    withManager((async, manager) {
      final c = openRoom(manager, 2);
      c[0].send({'t': 'start'});
      async.elapse(const Duration(seconds: 4));
      final id = c[1].id;
      c[1].act('answer', {'choice': solve(c[1].game['question'] as Map<String, dynamic>)});
      c[0].act('answer', {'choice': 0});
      final score = (c[0].game['scores'] as Map)[id] as int;
      expect(score, greaterThan(500));
      c[1].close();
      final back = TestClient(manager)
        ..send({'t': 'resume', 'code': c[0].code, 'token': c[1].token});
      expect(back.id, id);
      expect((back.game['scores'] as Map)[id], score);
      final thief = TestClient(manager)
        ..send({'t': 'resume', 'code': c[0].code, 'token': 'faux'});
      expect(thief.inbox.single['t'], 'gone');
    });
  });

  test('l\'hôte absent est remplacé, le salon vide est supprimé', () {
    withManager((async, manager) {
      final c = openRoom(manager, 2);
      c[0].close();
      expect(c[1].state['host'], isNot(c[1].id));
      async.elapse(const Duration(seconds: 21));
      expect(c[1].state['host'], c[1].id);
      c[1].close();
      async.elapse(const Duration(minutes: 12));
      expect(manager.rooms, isEmpty);
    });
  });

  test('partie Wi-Fi : un seul salon, au code imposé', () {
    withManager((async, _) {
      final manager = RoomManager(fixedCode: 'ABCDEFG');
      final a = TestClient(manager)..send({'t': 'create', 'name': 'A'});
      expect(a.code, 'ABCDEFG');
      final b = TestClient(manager)..send({'t': 'create', 'name': 'B'});
      expect(b.lastError, contains('déjà ouvert'));
      manager.dispose();
    });
  });
}
