import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class OrdreScreen extends StatefulWidget {
  const OrdreScreen(this.session, this.room, this.game, {super.key});
  final Session session;
  final RoomState room;
  final OrdreView game;

  @override
  State<OrdreScreen> createState() => _OrdreScreenState();
}

class _OrdreScreenState extends State<OrdreScreen> {
  int? _selected;

  OrdreView get game => widget.game;
  bool get _canPlay =>
      game.current == widget.room.you && game.phase == 'place';

  @override
  void didUpdateWidget(OrdreScreen old) {
    super.didUpdateWidget(old);
    if (!game.hand.any((c) => c.id == _selected)) _selected = null;
  }

  void _place(int slot) {
    widget.session.act('place', {'card': _selected, 'slot': slot});
  }

  String get _status {
    final last = game.last;
    if (last != null) {
      final you = last.player == widget.room.you;
      final name = widget.room.player(last.player)?.name ?? '';
      return last.correct
          ? (you ? 'Bien placé !' : '$name a bien placé')
          : (you ? 'Mal placé, tu repioches' : '$name s\'est trompé');
    }
    if (!_canPlay) {
      return 'Au tour de ${widget.room.player(game.current)?.name ?? ''}';
    }
    return _selected == null
        ? 'À toi : choisis une carte'
        : 'Où la places-tu ?';
  }

  @override
  Widget build(BuildContext context) {
    final placing = _canPlay && _selected != null;
    final last = game.last;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_status,
                      textAlign: TextAlign.center,
                      style: Q.h2.copyWith(color: Colors.white)),
                  const SizedBox(height: 10),
                  TimerBar(game),
                  const SizedBox(height: 12),
                  _Hands(widget.room, game),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: PageBody(
            children: [
              if (last != null && !last.correct) ...[
                _TimelineCard(last.card, color: Q.wrong),
                const SizedBox(height: 14),
              ],
              if (placing) _Slot('Avant', () => _place(0)),
              for (var i = 0; i < game.timeline.length; i++) ...[
                _TimelineCard(
                  game.timeline[i],
                  color: last != null &&
                          last.correct &&
                          last.card.id == game.timeline[i].id
                      ? Q.right
                      : Q.card,
                ),
                if (placing)
                  _Slot(i == game.timeline.length - 1 ? 'Après' : 'Entre les deux',
                      () => _place(i + 1))
                else
                  const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        _Hand(
          cards: game.hand,
          selected: _selected,
          onSelect: _canPlay ? (id) => setState(() => _selected = id) : null,
        ),
      ],
    );
  }
}

/// Combien de cartes il reste à chacun.
class _Hands extends StatelessWidget {
  const _Hands(this.room, this.game);
  final RoomState room;
  final OrdreView game;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in room.players)
            if (game.handCounts[p.id] case final n?)
              Semantics(
                label: '${p.name} : $n cartes',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
                  decoration: BoxDecoration(
                    color: Q.tableLight,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: p.id == game.current ? Q.gold : Q.tableLight,
                        width: 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Pawn(p, size: 26, faded: !p.connected),
                      const SizedBox(width: 8),
                      Text('$n', style: Q.strong.copyWith(color: Colors.white)),
                      const SizedBox(width: 4),
                      const Icon(Icons.style, size: 16, color: Q.mint),
                    ],
                  ),
                ),
              ),
        ],
      );
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard(this.card, {required this.color});
  final EventCard card;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 108,
              child: Text(card.yearLabel, style: Q.h2.copyWith(color: Q.ink)),
            ),
            Expanded(
                child: Text(card.title,
                    style: Q.strong.copyWith(color: Q.ink))),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 14,
              backgroundColor: card.theme.color,
              child: Icon(card.theme.icon, size: 16, color: Q.ink),
            ),
          ],
        ),
      );
}

class _Slot extends StatelessWidget {
  const _Slot(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: OutlinedButton.icon(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: Q.gold,
            side: const BorderSide(color: Q.gold, width: 1.5),
            minimumSize: const Size(64, 46),
            textStyle: Q.strong.copyWith(fontFamily: 'Bricolage'),
          ),
          icon: const Icon(Icons.add, size: 20),
          label: Text(label),
        ),
      );
}

class _Hand extends StatelessWidget {
  const _Hand(
      {required this.cards, required this.selected, required this.onSelect});
  final List<EventCard> cards;
  final int? selected;
  final void Function(int id)? onSelect;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Q.tableLight,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in cards)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Semantics(
                      button: true,
                      selected: c.id == selected,
                      child: Material(
                        color: c.id == selected ? Q.gold : Q.card,
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap:
                              onSelect == null ? null : () => onSelect!(c.id),
                          child: Container(
                            width: 150,
                            constraints: const BoxConstraints(minHeight: 112),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor: c.theme.color,
                                  child: Icon(c.theme.icon,
                                      size: 14, color: Q.ink),
                                ),
                                const SizedBox(height: 8),
                                Text(c.title,
                                    style: Q.small.copyWith(
                                        color: Q.ink,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
