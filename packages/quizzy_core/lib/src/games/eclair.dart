import '../data/questions.dart';
import '../game.dart';
import '../themes.dart';

/// Quiz éclair : tout le monde répond en même temps, la vitesse paie.
class EclairGame extends Game {
  EclairGame(super.ctx, super.players);

  static const readyTime = Duration(seconds: 4);
  static const answerTime = Duration(seconds: 20);
  static const revealTime = Duration(seconds: 6);

  static int questionCount(GameLength l) => switch (l) {
        GameLength.courte => 8,
        GameLength.normale => 12,
        GameLength.longue => 20,
      };

  late final int total = questionCount(ctx.length);
  late final List<QuizTheme> _themes = List.of(ctx.themes)..shuffle(ctx.random);
  late final Map<String, int> scores = {for (final p in order) p: 0};
  final Map<String, int> _choices = {};
  final Map<String, int> _gains = {};

  String phase = 'ready';
  int index = 0;
  late AskedQuestion question = _draw();

  AskedQuestion _draw() =>
      ctx.deck.draw(_themes[index % _themes.length]);

  @override
  void start() {
    timer.start(readyTime, _ask);
    ctx.changed();
  }

  void _ask() {
    phase = 'question';
    timer.start(answerTime, _reveal);
    ctx.changed();
  }

  @override
  void handle(String playerId, Map<String, dynamic> action) {
    if (phase != 'question' || action['type'] != 'answer') return;
    if (!order.contains(playerId) || _choices.containsKey(playerId)) return;
    final choice = readInt(action['choice']);
    if (choice == null || choice < 0 || choice >= question.options.length) {
      return;
    }
    _choices[playerId] = choice;
    if (choice == question.correct) {
      final left =
          timer.remaining.inMilliseconds / answerTime.inMilliseconds;
      _gains[playerId] = 500 + (500 * left).round();
    }
    if (!_revealIfComplete()) ctx.changed();
  }

  bool _revealIfComplete() {
    final waiting = order
        .where((p) => ctx.isConnected(p) && !_choices.containsKey(p))
        .isNotEmpty;
    if (phase != 'question' || waiting || _choices.isEmpty) return false;
    _reveal();
    return true;
  }

  void _reveal() {
    phase = 'reveal';
    _gains.forEach((p, g) => scores[p] = (scores[p] ?? 0) + g);
    timer.start(revealTime, _next);
    ctx.changed();
  }

  void _next() {
    index++;
    if (index >= total) {
      timer.cancel();
      ctx.finished();
      return;
    }
    _choices.clear();
    _gains.clear();
    question = _draw();
    _ask();
  }

  @override
  void connectionChanged(String playerId) => _revealIfComplete();

  @override
  void playerLeft(String playerId) {
    order.remove(playerId);
    scores.remove(playerId);
    _choices.remove(playerId);
    _gains.remove(playerId);
    if (order.isEmpty) {
      timer.cancel();
    } else {
      _revealIfComplete();
    }
  }

  @override
  Map<String, dynamic> view(String playerId) => {
        'kind': GameKind.eclair.name,
        'phase': phase,
        'index': index,
        'total': total,
        ...clock,
        'scores': scores,
        'answered': _choices.keys.toList(),
        'choice': _choices[playerId],
        if (phase != 'ready') 'question': question.publicJson(),
        if (phase == 'reveal') ...{
          'correct': question.correct,
          'fact': question.fact,
          'choices': _choices,
          'gains': _gains,
        },
      };

  @override
  List<Standing> standings() =>
      [for (final p in order) Standing(p, scores[p]!, '${scores[p]} pts')];
}
