import 'package:flutter/material.dart';
import 'package:quizzy_core/quizzy_core.dart' show GameKind;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'screens/course.dart';
import 'screens/eclair.dart';
import 'screens/home.dart';
import 'screens/lobby.dart';
import 'screens/ordre.dart';
import 'screens/results.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(QuizzyApp(Session(await SharedPreferences.getInstance())));
}

class QuizzyApp extends StatefulWidget {
  const QuizzyApp(this.session, {super.key});
  final Session session;

  @override
  State<QuizzyApp> createState() => _QuizzyAppState();
}

class _QuizzyAppState extends State<QuizzyApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    widget.session.onMessage = (text) => _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Quizzy',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        scaffoldMessengerKey: _messenger,
        home: ListenableBuilder(
          listenable: widget.session,
          builder: (context, _) {
            final room = widget.session.room;
            return room == null
                ? HomeScreen(widget.session)
                : RoomShell(widget.session, room);
          },
        ),
      );
}

/// Cadre commun au salon : code, bouton quitter, état de la connexion.
class RoomShell extends StatelessWidget {
  const RoomShell(this.session, this.room, {super.key});
  final Session session;
  final RoomState room;

  Future<void> _leave(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Quitter le salon ?',
      text: session.isLocalHost
          ? 'La partie est hébergée sur cet appareil : elle s\'arrêtera '
              'pour tout le monde.'
          : room.phase == 'game'
              ? 'Tu perdras ta place et tes points dans cette partie.'
              : 'Tu pourras revenir avec le code du salon.',
      yes: 'Quitter',
    );
    if (ok) await session.leave();
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (room.phase) {
      'results' => ResultsScreen(session, room),
      'game' => switch (room.game!) {
          final EclairView g => EclairScreen(session, room, g),
          final CourseView g => CourseScreen(session, room, g),
          final OrdreView g => OrdreScreen(session, room, g),
        },
      _ => LobbyScreen(session, room),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(context);
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Q.table,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leading: IconButton(
            onPressed: () => _leave(context),
            icon: const Icon(Icons.close),
            tooltip: 'Quitter le salon',
          ),
          title: Text(
            room.phase == 'lobby' ? 'Salon' : room.kind.label,
            style: Q.h2.copyWith(color: Colors.white),
          ),
          actions: [
            IconButton(
              onPressed: () => showRules(context, room.kind),
              icon: const Icon(Icons.help_outline),
              tooltip: 'Règles du jeu',
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (session.reconnecting) const _ReconnectBanner(),
              Expanded(
                child: AbsorbPointer(
                  absorbing: session.reconnecting,
                  child: body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReconnectBanner extends StatelessWidget {
  const _ReconnectBanner();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Q.gold,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: const Text(
          'Connexion perdue. Ta place est gardée, on te reconnecte…',
          textAlign: TextAlign.center,
          style: Q.strong,
        ),
      );
}

void showRules(BuildContext context, GameKind kind) {
  final rules = switch (kind) {
    GameKind.eclair => const [
        'Tout le monde répond en même temps à la même question.',
        'Une bonne réponse vaut de 500 à 1 000 points : plus tu es rapide, '
            'plus tu en marques.',
        'Une mauvaise réponse ne retire rien. Le meilleur total gagne.',
      ],
    GameKind.course => const [
        'À ton tour, lance le dé puis choisis de quel côté avancer.',
        'La case donne le thème de la question. Sur une étoile, tu le choisis.',
        'Une bonne réponse rapporte le jeton de ce thème et te laisse '
            'rejouer, trois fois de suite au maximum.',
        'Le premier à réunir assez de jetons différents gagne.',
      ],
    GameKind.ordre => const [
        'À ton tour, choisis un événement de ta main et place-le au bon '
            'endroit sur la frise.',
        'Bien placé, il y reste. Mal placé, il est écarté et tu en pioches '
            'un autre.',
        'Le premier à vider sa main gagne, une fois le tour de table fini.',
      ],
  };
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Q.card,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(kind.label, style: Q.h1),
            for (final r in rules)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(r, style: Q.body),
              ),
          ],
        ),
      ),
    ),
  );
}
