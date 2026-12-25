import '../data/events.dart';
import '../game.dart';
import '../themes.dart';

/// Le Juste Ordre : replacer des événements sur une frise commune.
class OrdreGame extends TurnGame {
  OrdreGame(super.ctx, super.players);

  static const placeTime = Duration(seconds: 60);
  static const revealTime = Duration(seconds: 6);

  static int handSize(GameLength l) => switch (l) {
        GameLength.courte => 3,
        GameLength.normale => 5,
        GameLength.longue => 7,
      };

  late final List<int> _deck = [
    for (var i = 0; i < historicalEvents.length; i++) i,
  ]..shuffle(ctx.random);
  final List<int> _discard = [];
  final List<int> timeline = [];
  final Map<String, List<int>> hands = {};

  String phase = 'place';
  Map<String, dynamic>? last;

  @override
  void start() {
    timeline.add(_deck.removeLast());
    final size = handSize(ctx.length);
    for (final p in order) {
      hands[p] = [for (var i = 0; i < size; i++) _deck.removeLast()];
    }
    beginTurn();
  }

  @override
  void beginTurn() {
    phase = 'place';
    last = null;
    startTurnTimer(placeTime, nextTurn);
    ctx.changed();
  }

  /// Tout le monde a joué autant de fois : la première main vide gagne.
  @override
  bool roundEnded() => hands.values.any((h) => h.isEmpty);

  @override
  void handle(String playerId, Map<String, dynamic> action) {
    if (playerId != current || phase != 'place') return;
    if (action['type'] != 'place') return;
    final card = readInt(action['card']);
    final slot = readInt(action['slot']);
    final hand = hands[current]!;
    if (card == null || !hand.contains(card)) return;
    if (slot == null || slot < 0 || slot > timeline.length) return;

    final year = historicalEvents[card].year;
    // À année égale, avant ou après sont tous les deux justes.
    final right = (slot == 0 ||
            historicalEvents[timeline[slot - 1]].year <= year) &&
        (slot == timeline.length ||
            historicalEvents[timeline[slot]].year >= year);

    hand.remove(card);
    if (right) {
      timeline.insert(slot, card);
    } else {
      _drawInto(hand);
      _discard.add(card);
    }
    last = {
      'player': current,
      'card': _publicCard(card, withYear: true),
      'correct': right,
    };
    phase = 'reveal';
    timer.start(revealTime, nextTurn);
    ctx.changed();
  }

  void _drawInto(List<int> hand) {
    if (_deck.isEmpty) {
      _deck.addAll(_discard..shuffle(ctx.random));
      _discard.clear();
    }
    if (_deck.isNotEmpty) hand.add(_deck.removeLast());
  }

  Map<String, dynamic> _publicCard(int id, {required bool withYear}) {
    final e = historicalEvents[id];
    return {
      'id': id,
      'title': e.title,
      'theme': e.theme.index,
      if (withYear) 'year': e.year,
    };
  }

  @override
  void playerLeft(String playerId) {
    _discard.addAll(hands.remove(playerId) ?? const []);
    super.playerLeft(playerId);
  }

  @override
  Map<String, dynamic> view(String playerId) => {
        'kind': GameKind.ordre.name,
        'phase': phase,
        ...clock,
        'current': current,
        'timeline': [
          for (final id in timeline) _publicCard(id, withYear: true),
        ],
        'hand': [
          for (final id in hands[playerId] ?? const <int>[])
            _publicCard(id, withYear: false),
        ],
        'handCounts': {for (final e in hands.entries) e.key: e.value.length},
        'last': last,
      };

  @override
  List<Standing> standings() => [
        for (final p in order)
          Standing(
            p,
            -hands[p]!.length,
            hands[p]!.isEmpty
                ? 'Main vide'
                : '${hands[p]!.length} carte${hands[p]!.length > 1 ? 's' : ''} en main',
          ),
      ];
}
