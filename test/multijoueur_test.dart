import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/models.dart';
import 'package:quizzy/session.dart';
import 'package:quizzy_core/quizzy_core.dart';
import 'package:quizzy_core/server.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Attend que l'état reçu par l'appli remplisse une condition.
Future<void> until(bool Function() ready, String what) async {
  final watch = Stopwatch()..start();
  while (!ready()) {
    if (watch.elapsed > const Duration(seconds: 15)) fail('Attendu : $what');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  late QuizzyServer server;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    server = await QuizzyServer.start(manager: RoomManager(), port: 0);
  });
  tearDown(() => server.close());

  Future<Session> player(String name) async {
    final s = Session(prefs);
    await s.saveProfile(name: name);
    await s.saveServer('127.0.0.1:${server.port}');
    return s;
  }

  test('deux applis jouent ensemble sur le vrai serveur', () async {
    final lea = await player('Léa');
    final tom = await player('Tom');
    final errors = <String>[];
    tom.onMessage = errors.add;

    await lea.createOnline();
    await until(() => lea.room != null, 'salon créé');

    await tom.join('ZZZZ');
    expect(errors.single, contains('Aucun salon'));
    expect(tom.room, isNull);

    await tom.join(lea.room!.code.toLowerCase());
    await until(() => lea.room!.players.length == 2, 'Tom est entré');

    lea.configure(length: GameLength.courte, themes: [QuizTheme.sport]);
    await until(() => tom.room!.themes.length == 1, 'réglages reçus');
    lea.start();
    EclairView game(Session s) => s.room!.game! as EclairView;
    await until(
        () => tom.room!.phase == 'game' && game(tom).phase == 'question',
        'première question');

    final q = game(lea).question!;
    expect(game(tom).question!.text, q.text);
    final answer = questionBank[QuizTheme.sport]!
        .firstWhere((e) => e.text == q.text)
        .answer;
    final good = q.options.indexOf(answer);
    lea.act('answer', {'choice': good});
    await until(() => game(tom).answered.length == 1, 'réponse de Léa');
    expect(game(tom).correct, isNull);
    tom.act('answer', {'choice': (good + 1) % 4});
    await until(() => game(tom).phase == 'reveal', 'révélation');
    expect(game(tom).scores[lea.room!.you], greaterThan(500));
    expect(game(tom).scores[tom.room!.you], 0);

    // Tom relance son appli et retrouve sa place.
    final id = tom.room!.you;
    final tomAgain = Session(prefs);
    // Les deux joueurs partagent ces préférences : Tom a écrit en dernier.
    await tomAgain.resume();
    await until(() => tomAgain.room != null, 'place reprise');
    expect(tomAgain.room!.you, id);
    await until(() => tom.room == null, 'ancienne fenêtre fermée');

    await tomAgain.leave();
    await until(() => lea.room!.players.length == 1, 'départ de Tom');
    await lea.leave();
    expect(lea.room, isNull);
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('serveur coupé : message clair, pas de blocage', () async {
    final lea = await player('Léa');
    final errors = <String>[];
    lea.onMessage = errors.add;
    await lea.saveServer('127.0.0.1:1');
    await lea.createOnline();
    expect(errors.single, contains('Connexion impossible'));
    expect(lea.busy, isFalse);
  });
}
