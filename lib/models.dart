import 'package:quizzy_core/quizzy_core.dart';

typedef Json = Map<String, dynamic>;

List<int> _ints(Object? v) => [for (final e in v as List? ?? const []) e as int];

Map<String, int> _scores(Object? v) => {
      for (final e in (v as Map? ?? const {}).entries)
        e.key as String: e.value as int,
    };

class PlayerInfo {
  PlayerInfo.of(Json j)
      : id = j['id'] as String,
        name = j['name'] as String,
        avatar = j['avatar'] as int,
        connected = j['connected'] as bool? ?? true;
  final String id;
  final String name;
  final int avatar;
  final bool connected;
}

class ResultLine {
  ResultLine.of(Json j)
      : player = PlayerInfo.of(j),
        detail = j['detail'] as String,
        rank = j['rank'] as int;
  final PlayerInfo player;
  final String detail;
  final int rank;
}

/// L'état complet du salon, tel que le serveur l'envoie à ce joueur.
class RoomState {
  RoomState.of(Json j)
      : code = j['code'] as String,
        you = j['you'] as String,
        host = j['host'] as String?,
        phase = j['phase'] as String,
        players = [
          for (final p in j['players'] as List) PlayerInfo.of(p as Json),
        ],
        kind = GameKind.values.byName((j['settings'] as Json)['game'] as String),
        length = GameLength.values
            .byName((j['settings'] as Json)['length'] as String),
        themes = [
          for (final i in _ints((j['settings'] as Json)['themes']))
            QuizTheme.values[i],
        ],
        game = j['game'] == null ? null : GameView.of(j['game'] as Json),
        results = [
          for (final r in j['results'] as List? ?? const [])
            ResultLine.of(r as Json),
        ];

  final String code;
  final String you;
  final String? host;
  final String phase;
  final List<PlayerInfo> players;
  final GameKind kind;
  final GameLength length;
  final List<QuizTheme> themes;
  final GameView? game;
  final List<ResultLine> results;

  bool get isHost => you == host;

  PlayerInfo? player(String? id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class QuestionView {
  QuestionView.of(Json j)
      : theme = QuizTheme.values[j['theme'] as int],
        text = j['text'] as String,
        options = [for (final o in j['options'] as List) o as String];
  final QuizTheme theme;
  final String text;
  final List<String> options;
}

sealed class GameView {
  GameView(Json j)
      : phase = j['phase'] as String,
        total = Duration(milliseconds: j['totalMs'] as int),
        deadline = DateTime.now()
            .add(Duration(milliseconds: j['remainingMs'] as int));

  factory GameView.of(Json j) => switch (j['kind']) {
        'eclair' => EclairView(j),
        'course' => CourseView(j),
        _ => OrdreView(j),
      };

  final String phase;
  final Duration total;

  /// Calculée à la réception : les horloges des appareils peuvent différer.
  final DateTime deadline;
}

QuestionView? _question(Json j) =>
    j['question'] == null ? null : QuestionView.of(j['question'] as Json);

class EclairView extends GameView {
  EclairView(super.j)
      : index = j['index'] as int,
        count = j['total'] as int,
        question = _question(j),
        scores = _scores(j['scores']),
        answered = {for (final a in j['answered'] as List) a as String},
        choice = j['choice'] as int?,
        correct = j['correct'] as int?,
        fact = j['fact'] as String?,
        choices = _scores(j['choices']),
        gains = _scores(j['gains']);
  final int index;
  final int count;
  final QuestionView? question;
  final Map<String, int> scores;
  final Set<String> answered;
  final int? choice;
  final int? correct;
  final String? fact;
  final Map<String, int> choices;
  final Map<String, int> gains;
}

class CourseView extends GameView {
  CourseView(super.j)
      : board = _ints(j['board']),
        goal = j['goal'] as int,
        themes = [for (final i in _ints(j['themes'])) QuizTheme.values[i]],
        positions = _scores(j['positions']),
        tokens = {
          for (final e in (j['tokens'] as Map).entries)
            e.key as String: _ints(e.value).toSet(),
        },
        current = j['current'] as String,
        die = j['die'] as int?,
        targets = _ints(j['targets']),
        question = _question(j),
        correct = j['correct'] as int?,
        fact = j['fact'] as String?,
        choice = j['choice'] as int?,
        wonToken = j['wonToken'] as bool? ?? false,
        streak = j['streak'] as int;
  final List<int> board;
  final int goal;
  final List<QuizTheme> themes;
  final Map<String, int> positions;
  final Map<String, Set<int>> tokens;
  final String current;
  final int? die;
  final List<int> targets;
  final QuestionView? question;
  final int? correct;
  final String? fact;
  final int? choice;
  final bool wonToken;
  final int streak;
}

class EventCard {
  EventCard.of(Json j)
      : id = j['id'] as int,
        title = j['title'] as String,
        theme = QuizTheme.values[j['theme'] as int],
        year = j['year'] as int?;
  final int id;
  final String title;
  final QuizTheme theme;
  final int? year;

  String get yearLabel => year! < 0 ? '${-year!} av. J.-C.' : '$year';
}

class PlacedCard {
  PlacedCard.of(Json j)
      : player = j['player'] as String,
        card = EventCard.of(j['card'] as Json),
        correct = j['correct'] as bool;
  final String player;
  final EventCard card;
  final bool correct;
}

class OrdreView extends GameView {
  OrdreView(super.j)
      : current = j['current'] as String,
        timeline = [
          for (final c in j['timeline'] as List) EventCard.of(c as Json),
        ],
        hand = [for (final c in j['hand'] as List) EventCard.of(c as Json)],
        handCounts = _scores(j['handCounts']),
        last = j['last'] == null ? null : PlacedCard.of(j['last'] as Json);
  final String current;
  final List<EventCard> timeline;
  final List<EventCard> hand;
  final Map<String, int> handCounts;
  final PlacedCard? last;
}
