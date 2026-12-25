import 'dart:async';
import 'dart:math';

import 'data/questions.dart';
import 'themes.dart';

/// Ce qu'un jeu connaît du salon qui l'héberge.
class GameContext {
  GameContext({
    required this.random,
    required this.now,
    required this.deck,
    required this.themes,
    required this.length,
    required this.isConnected,
    required this.changed,
    required this.finished,
  });

  final Random random;
  final DateTime Function() now;
  final QuestionDeck deck;
  final List<QuizTheme> themes;
  final GameLength length;
  final bool Function(String playerId) isConnected;

  /// À appeler après chaque changement visible par les joueurs.
  final void Function() changed;

  /// À appeler une seule fois, quand la partie est terminée.
  final void Function() finished;
}

/// Une ligne du classement final. Les ex æquo partagent le même rang.
class Standing {
  Standing(this.playerId, this.score, this.detail);
  final String playerId;
  final int score;
  final String detail;
}

abstract class Game {
  Game(this.ctx, List<String> players) : order = List.of(players);

  final GameContext ctx;
  final List<String> order;
  late final PhaseTimer timer = PhaseTimer(ctx.now);

  void start();

  /// Les actions invalides ou hors tour sont ignorées sans erreur : elles
  /// viennent le plus souvent d'un appui arrivé juste après la fin du temps.
  void handle(String playerId, Map<String, dynamic> action);

  /// L'état tel que [playerId] a le droit de le voir.
  Map<String, dynamic> view(String playerId);

  void connectionChanged(String playerId);
  void playerLeft(String playerId);
  List<Standing> standings();

  Map<String, dynamic> get clock => {
        'remainingMs': timer.remaining.inMilliseconds,
        'totalMs': timer.total.inMilliseconds,
      };

  void dispose() => timer.cancel();
}

/// Minuteur de phase dont on peut lire et raccourcir le temps restant.
class PhaseTimer {
  PhaseTimer(this._now);
  final DateTime Function() _now;

  Timer? _timer;
  DateTime? _end;
  void Function()? _callback;
  Duration total = Duration.zero;

  Duration get remaining {
    final end = _end;
    if (end == null) return Duration.zero;
    final left = end.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  void start(Duration duration, void Function() callback) {
    total = duration;
    _callback = callback;
    _arm(duration);
  }

  void shortenTo(Duration max) {
    if (_timer != null && remaining > max) _arm(max);
  }

  void _arm(Duration d) {
    _timer?.cancel();
    _end = _now().add(d);
    _timer = Timer(d, () {
      _timer = null;
      _callback?.call();
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _end = null;
  }
}

/// Base des jeux au tour par tour.
abstract class TurnGame extends Game {
  TurnGame(super.ctx, super.players);

  /// Un joueur déconnecté ne bloque pas la table plus longtemps que ça.
  static const absentGrace = Duration(seconds: 10);

  int turn = 0;
  String get current => order[turn];

  void beginTurn();

  /// Renvoie `true` si la partie s'arrête à la fin de ce tour de table.
  bool roundEnded() => false;

  void nextTurn() {
    turn++;
    _wrapAndBegin();
  }

  void _wrapAndBegin() {
    if (turn >= order.length) {
      turn = 0;
      if (roundEnded()) {
        timer.cancel();
        ctx.finished();
        return;
      }
    }
    beginTurn();
  }

  void startTurnTimer(Duration d, void Function() onTimeout) {
    timer.start(d, onTimeout);
    if (!ctx.isConnected(current)) timer.shortenTo(absentGrace);
  }

  @override
  void connectionChanged(String playerId) {
    if (playerId == current && !ctx.isConnected(playerId)) {
      timer.shortenTo(absentGrace);
    }
  }

  @override
  void playerLeft(String playerId) {
    final index = order.indexOf(playerId);
    if (index < 0) return;
    final wasCurrent = index == turn;
    order.removeAt(index);
    if (order.isEmpty) {
      timer.cancel();
      return;
    }
    if (index < turn) turn--;
    if (wasCurrent) _wrapAndBegin();
  }
}

/// Lit un entier envoyé par un client, sans jamais lever d'erreur.
int? readInt(Object? value) => value is int ? value : null;
