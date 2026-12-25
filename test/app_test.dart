import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/main.dart';
import 'package:quizzy/models.dart';
import 'package:quizzy/session.dart';
import 'package:quizzy/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Session> newSession() async {
  SharedPreferences.setMockInitialValues({});
  return Session(await SharedPreferences.getInstance());
}

RoomState room({String phase = 'lobby', Json? game, List<Json>? results}) =>
    RoomState.of({
      'code': 'ABCD',
      'you': 'a',
      'host': 'a',
      'phase': phase,
      'players': [
        for (var i = 0; i < 8; i++)
          <String, dynamic>{
            'id': String.fromCharCode(97 + i),
            'name': i == 0 ? 'Léa' : 'Maximilien-Jean$i',
            'avatar': i,
            'connected': i != 3,
          },
      ],
      'settings': <String, dynamic>{
        'game': game?['kind'] ?? 'eclair',
        'length': 'normale',
        'themes': [0, 1, 2, 3, 4, 5, 6, 7],
      },
      if (game != null) 'game': game,
      if (results != null) 'results': results,
    });

const ids = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
final question = <String, dynamic>{
  'theme': 3,
  'text': 'Dans quel roman apparaît Phileas Fogg, parti faire un très long '
      'voyage avec son valet ?',
  'options': [
    'Le Tour du monde en quatre-vingts jours',
    'Vingt mille lieues sous les mers',
    'Michel Strogoff',
    'L\'Île mystérieuse',
  ],
};
const clock = {'remainingMs': 9000, 'totalMs': 20000};

Json card(int id, [int? year]) => {
      'id': id,
      'title': 'Abolition définitive de l\'esclavage en France',
      'theme': 0,
      if (year != null) 'year': year,
    };

void main() {
  final screens = <String, RoomState Function()>{
    'salon': room,
    'éclair, question': () => room(phase: 'game', game: {
          'kind': 'eclair',
          'phase': 'question',
          'index': 0,
          'total': 8,
          ...clock,
          'scores': {for (final i in ids) i: 12000},
          'answered': ['b'],
          'choice': null,
          'question': question,
        }),
    'éclair, réponse': () => room(phase: 'game', game: {
          'kind': 'eclair',
          'phase': 'reveal',
          'index': 0,
          'total': 8,
          ...clock,
          'scores': {for (final i in ids) i: 12000},
          'answered': ids,
          'choice': 0,
          'question': question,
          'correct': 0,
          'fact': 'Un complément.',
          'choices': {for (final i in ids) i: 0},
          'gains': {for (final i in ids) i: 950},
        }),
    for (final phase in ['roll', 'move', 'pick', 'question'])
      'course, $phase': () => room(phase: 'game', game: {
            'kind': 'course',
            'phase': phase,
            ...clock,
            'board': [for (var i = 0; i < 24; i++) i % 6 == 0 ? -1 : i % 8],
            'goal': 8,
            'themes': [0, 1, 2, 3, 4, 5, 6, 7],
            'positions': {for (final i in ids) i: 0},
            'tokens': {
              for (final i in ids) i: [0, 1, 2, 3, 4, 5, 6],
            },
            'current': 'a',
            'streak': 0,
            'die': phase == 'roll' ? null : 4,
            'targets': phase == 'move' ? [4, 20] : <int>[],
            if (phase == 'question') 'question': question,
          }),
    'ordre': () => room(phase: 'game', game: {
          'kind': 'ordre',
          'phase': 'place',
          ...clock,
          'current': 'a',
          'timeline': [card(0, -490), card(1, 1848)],
          'hand': [for (var i = 2; i < 9; i++) card(i)],
          'handCounts': {for (final i in ids) i: 7},
          'last': null,
        }),
    'résultats': () => room(phase: 'results', results: [
          for (var i = 0; i < 8; i++)
            <String, dynamic>{
              'id': ids[i],
              'name': 'Maximilien-Jean$i',
              'avatar': i,
              'detail': '7 cartes en main',
              'rank': i + 1,
            },
        ]),
  };

  // Petit téléphone, grand écran, et texte agrandi : rien ne doit déborder.
  for (final MapEntry(key: name, value: build) in screens.entries) {
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(390, 844), 1.4),
      (Size(1280, 800), 1.0),
    ]) {
      testWidgets('$name tient en $size, texte ×$scale', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final session = await newSession();
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(),
          home: RoomShell(session, build()),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('l\'accueil tient sur un petit téléphone', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = await newSession();
    session.savedSeat = SavedSeat('ws://x/ws', 'ABCDEFG', 'jeton');
    await tester.pumpWidget(QuizzyApp(session));
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'accueil réclame un pseudo', (tester) async {
    await tester.pumpWidget(QuizzyApp(await newSession()));
    await tester.enterText(find.byType(TextField).last, 'abcd');
    expect(find.text('ABCD'), findsOneWidget);
    await tester.tap(find.text('Entrer'));
    await tester.pump();
    expect(find.text('Choisis un pseudo pour jouer'), findsOneWidget);
  });

  test('adresses de serveur', () {
    expect(Session.socketUrl('quizzy.exemple.fr'), 'wss://quizzy.exemple.fr/ws');
    expect(Session.socketUrl('192.168.1.5:8787'), 'ws://192.168.1.5:8787/ws');
    expect(Session.socketUrl('http://localhost:8787/'), 'ws://localhost:8787/ws');
    expect(Session.socketUrl('  '), isNull);
  });
}
