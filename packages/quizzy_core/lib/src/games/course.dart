import '../data/questions.dart';
import '../game.dart';
import '../themes.dart';

/// Course aux thèmes : un plateau en boucle, un dé, un jeton par thème.
class CourseGame extends TurnGame {
  CourseGame(super.ctx, super.players);

  static const boardSize = 24;
  static const minThemes = 3;
  static const maxStreak = 3;
  static const decisionTime = Duration(seconds: 30);
  static const answerTime = Duration(seconds: 25);
  static const revealTime = Duration(seconds: 5);

  /// Case joker : le joueur choisit son thème.
  static const joker = -1;

  static int goalFor(GameLength l, int themeCount) {
    final goal = switch (l) {
      GameLength.courte => 3,
      GameLength.normale => 5,
      GameLength.longue => QuizTheme.values.length,
    };
    return goal < themeCount ? goal : themeCount;
  }

  late final int goal = goalFor(ctx.length, ctx.themes.length);
  late final List<int> board = _buildBoard();
  late final Map<String, int> positions = {for (final p in order) p: 0};
  late final Map<String, Set<int>> tokens = {
    for (final p in order) p: <int>{},
  };

  String phase = 'roll';
  int? die;
  int streak = 0;
  bool wonToken = false;
  int? choice;
  AskedQuestion? question;

  List<int> _buildBoard() {
    final themes = ctx.themes.map((t) => t.index).toList()
      ..shuffle(ctx.random);
    var next = 0;
    return [
      for (var i = 0; i < boardSize; i++)
        i % 6 == 0 ? joker : themes[next++ % themes.length],
    ];
  }

  List<int> get targets {
    final d = die;
    if (d == null) return const [];
    final from = positions[current]!;
    return [(from - d) % boardSize, (from + d) % boardSize];
  }

  @override
  void start() => beginTurn();

  @override
  void beginTurn() {
    streak = 0;
    _askRoll();
  }

  void _askRoll() {
    phase = 'roll';
    die = null;
    question = null;
    choice = null;
    wonToken = false;
    startTurnTimer(decisionTime, () {
      ctx.isConnected(current) ? _roll() : nextTurn();
    });
    ctx.changed();
  }

  void _roll() {
    die = ctx.random.nextInt(6) + 1;
    phase = 'move';
    startTurnTimer(decisionTime, () => _move(targets.last));
    ctx.changed();
  }

  void _move(int target) {
    positions[current] = target;
    final cell = board[target];
    if (cell == joker) {
      phase = 'pick';
      startTurnTimer(decisionTime, () {
        final missing = ctx.themes
            .where((t) => !tokens[current]!.contains(t.index))
            .toList();
        _ask(missing[ctx.random.nextInt(missing.length)]);
      });
      ctx.changed();
    } else {
      _ask(QuizTheme.values[cell]);
    }
  }

  void _ask(QuizTheme theme) {
    question = ctx.deck.draw(theme);
    phase = 'question';
    startTurnTimer(answerTime, () => _answer(null));
    ctx.changed();
  }

  void _answer(int? picked) {
    choice = picked;
    final right = picked == question!.correct;
    phase = 'reveal';
    if (right) {
      streak++;
      wonToken = tokens[current]!.add(question!.theme.index);
    }
    final won = tokens[current]!.length >= goal;
    timer.start(revealTime, () {
      if (won) {
        timer.cancel();
        ctx.finished();
      } else if (right && streak < maxStreak) {
        _askRoll();
      } else {
        nextTurn();
      }
    });
    ctx.changed();
  }

  @override
  void handle(String playerId, Map<String, dynamic> action) {
    if (playerId != current) return;
    final value = readInt(action['value']);
    switch ((phase, action['type'])) {
      case ('roll', 'roll'):
        _roll();
      case ('move', 'move') when targets.contains(value):
        _move(value!);
      case ('pick', 'pick') when ctx.themes.any((t) => t.index == value):
        _ask(QuizTheme.values[value!]);
      case ('question', 'answer')
          when value != null &&
              value >= 0 &&
              value < question!.options.length:
        _answer(value);
    }
  }

  @override
  void playerLeft(String playerId) {
    positions.remove(playerId);
    tokens.remove(playerId);
    super.playerLeft(playerId);
  }

  @override
  Map<String, dynamic> view(String playerId) => {
        'kind': GameKind.course.name,
        'phase': phase,
        ...clock,
        'board': board,
        'goal': goal,
        'themes': [for (final t in ctx.themes) t.index],
        'positions': positions,
        'tokens': {for (final e in tokens.entries) e.key: e.value.toList()},
        'current': current,
        'streak': streak,
        'die': die,
        'targets': phase == 'move' ? targets : const <int>[],
        if (question != null) 'question': question!.publicJson(),
        if (phase == 'reveal') ...{
          'correct': question!.correct,
          'fact': question!.fact,
          'choice': choice,
          'wonToken': wonToken,
        },
      };

  @override
  List<Standing> standings() => [
        for (final p in order)
          Standing(p, tokens[p]!.length,
              '${tokens[p]!.length} jeton${tokens[p]!.length > 1 ? 's' : ''}'),
      ];
}
