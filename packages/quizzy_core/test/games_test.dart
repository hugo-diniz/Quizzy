import 'package:quizzy_core/quizzy_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  void begin(List<TestClient> c, String game, {String length = 'courte'}) {
    c[0]
      ..send({'t': 'settings', 'game': game, 'length': length})
      ..send({'t': 'start'});
  }

  TestClient whoseTurn(List<TestClient> c) =>
      c.firstWhere((x) => x.id == c.first.game['current']);

  group('Quiz éclair', () {
    test('partie complète : le bon répondeur gagne, la vitesse compte', () {
      withManager((async, manager) {
        final c = openRoom(manager, 3);
        begin(c, 'eclair');
        async.elapse(const Duration(seconds: 4));
        var rounds = 0;
        while (c[0].state['phase'] == 'game') {
          final q = c[0].game['question'] as Map<String, dynamic>;
          final good = solve(q);
          c[0].act('answer', {'choice': good});
          async.elapse(const Duration(seconds: 5));
          c[1].act('answer', {'choice': good});
          c[1].act('answer', {'choice': (good + 1) % 4}); // trop tard
          c[2].act('answer', {'choice': (good + 1) % 4});
          expect(c[0].game['phase'], 'reveal');
          rounds++;
          async.elapse(const Duration(seconds: 6));
        }
        expect(rounds, 8);
        final results = c[0].state['results'] as List;
        expect([for (final r in results) (r as Map)['id']],
            [c[0].id, c[1].id, c[2].id]);
        expect((results.last as Map)['detail'], '0 pts');
      });
    });

    test('la bonne réponse ne fuit jamais avant la révélation', () {
      withManager((async, manager) {
        final c = openRoom(manager, 2);
        begin(c, 'eclair');
        expect(c[1].game.containsKey('question'), isFalse);
        async.elapse(const Duration(seconds: 4));
        c[0].act('answer', {'choice': 0});
        for (final k in ['correct', 'fact', 'choices', 'gains']) {
          expect(c[1].game.containsKey(k), isFalse, reason: k);
        }
        expect(c[1].game['choice'], isNull);
        async.elapse(const Duration(seconds: 20));
        expect(c[1].game['phase'], 'reveal');
      });
    });

    test('un joueur coupé ne bloque pas la question', () {
      withManager((async, manager) {
        final c = openRoom(manager, 2);
        begin(c, 'eclair');
        async.elapse(const Duration(seconds: 4));
        c[0].act('answer', {'choice': 0});
        expect(c[0].game['phase'], 'question');
        c[1].close();
        expect(c[0].game['phase'], 'reveal');
      });
    });
  });

  group('Course aux thèmes', () {
    test('partie complète jusqu\'à la victoire', () {
      withManager((async, manager) {
        final c = openRoom(manager, 2);
        begin(c, 'course');
        for (var i = 0; i < 500 && c[0].state['phase'] == 'game'; i++) {
          final p = whoseTurn(c);
          final other = c.firstWhere((x) => x != p);
          switch (p.game['phase']) {
            case 'roll':
              other.act('roll');
              expect(p.game['phase'], 'roll', reason: 'hors tour');
              p.act('roll');
            case 'move':
              p.act('move', {'value': -5});
              expect(p.game['phase'], 'move');
              p.act('move', {'value': (p.game['targets'] as List).first});
            case 'pick':
              p.act('pick', {'value': 0});
            case 'question':
              expect(other.game.containsKey('correct'), isFalse);
              p.act('answer',
                  {'value': solve(p.game['question'] as Map<String, dynamic>)});
            case 'reveal':
              async.elapse(const Duration(seconds: 5));
          }
        }
        expect(c[0].state['phase'], 'results');
        final first = (c[0].state['results'] as List).first as Map;
        expect(first['detail'], '3 jetons');
      });
    });

    test('trois bonnes réponses de suite au maximum', () {
      withManager((async, manager) {
        final c = openRoom(manager, 2);
        begin(c, 'course', length: 'longue');
        final starter = whoseTurn(c);
        var good = 0;
        while (whoseTurn(c) == starter) {
          switch (starter.game['phase']) {
            case 'roll':
              starter.act('roll');
            case 'move':
              starter.act(
                  'move', {'value': (starter.game['targets'] as List).last});
            case 'pick':
              starter.act('pick', {'value': 1});
            case 'question':
              good++;
              starter.act('answer', {
                'value': solve(starter.game['question'] as Map<String, dynamic>)
              });
            default:
              async.elapse(const Duration(seconds: 5));
          }
        }
        expect(good, 3);
      });
    });

    test('joueurs inactifs, absents ou partis : la partie avance', () {
      withManager((async, manager) {
        final c = openRoom(manager, 3);
        begin(c, 'course');
        async.elapse(const Duration(minutes: 5));
        expect(c[0].state['phase'], anyOf('game', 'results'));
        final gone = whoseTurn(c)..close();
        final rest = c.where((x) => x != gone).toList();
        async.elapse(const Duration(seconds: 25));
        expect(rest.first.game['current'], isNot(gone.id));
        final leaver = rest.firstWhere((x) => x.id == rest.first.game['current']);
        final last = rest.firstWhere((x) => x != leaver);
        leaver.send({'t': 'leave'});
        expect(last.game['current'], isNot(leaver.id));
        expect((last.game['positions'] as Map).keys, isNot(contains(leaver.id)));
      });
    });
  });

  group('Le Juste Ordre', () {
    int year(Object? id) => historicalEvents[id as int].year;

    int rightSlot(Map<String, dynamic> game, int card) {
      final line = game['timeline'] as List;
      return line.where((e) => ((e as Map)['year'] as int) < year(card)).length;
    }

    test('partie complète, frise toujours triée, tours égaux', () {
      withManager((async, manager) {
        final c = openRoom(manager, 2);
        begin(c, 'ordre', length: 'normale');
        final turns = <String, int>{};
        while (c[0].state['phase'] == 'game') {
          final p = whoseTurn(c);
          expect((p.game['hand'] as List).every((h) => !(h as Map).containsKey('year')),
              isTrue);
          final card = ((p.game['hand'] as List).first as Map)['id'] as int;
          turns.update(p.id, (n) => n + 1, ifAbsent: () => 1);
          p.act('place', {'card': card, 'slot': rightSlot(p.game, card)});
          expect((c[0].game['last'] as Map)['correct'], isTrue);
          final years = [
            for (final e in c[0].game['timeline'] as List) (e as Map)['year'] as int
          ];
          expect(years, [...years]..sort());
          async.elapse(const Duration(seconds: 6));
        }
        expect(turns.values, everyElement(5));
        final results = c[0].state['results'] as List;
        expect([for (final r in results) (r as Map)['rank']], [1, 1]);
      });
    });

    test('mal placé : carte écartée, une autre piochée', () {
      withManager((async, manager) {
        final c = openRoom(manager, 2);
        begin(c, 'ordre');
        final p = whoseTurn(c);
        final card = ((p.game['hand'] as List).first as Map)['id'] as int;
        final wrong = rightSlot(p.game, card) == 0 ? 1 : 0;
        p.act('place', {'card': card, 'slot': wrong});
        final hand = [for (final h in p.game['hand'] as List) (h as Map)['id']];
        expect(hand, hasLength(3));
        expect(hand, isNot(contains(card)));
        expect(p.game['timeline'], hasLength(1));
      });
    });

    test('le joueur en cours quitte : le tour passe', () {
      withManager((async, manager) {
        final c = openRoom(manager, 3);
        begin(c, 'ordre');
        final leaver = whoseTurn(c);
        final rest = c.where((x) => x != leaver).toList();
        leaver.send({'t': 'leave'});
        expect(rest.first.game['current'], isIn([for (final r in rest) r.id]));
        expect(rest.first.game['handCounts'], hasLength(2));
      });
    });
  });
}
