import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quizzy_core/quizzy_core.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class CourseScreen extends StatelessWidget {
  const CourseScreen(this.session, this.room, this.game, {super.key});
  final Session session;
  final RoomState room;
  final CourseView game;

  bool get _mine => game.current == room.you;
  String get _who => room.player(game.current)?.name ?? '';

  String get _status => switch (game.phase) {
        'roll' when _mine && game.streak > 0 => 'Bien joué, relance le dé',
        'roll' => _mine ? 'À toi de lancer le dé' : 'Au tour de $_who',
        'move' => _mine ? 'Choisis ta case' : '$_who choisit sa case',
        'pick' => _mine ? 'Choisis ton thème' : '$_who choisit un thème',
        'question' => _mine ? 'À toi de répondre' : '$_who répond',
        _ => game.choice == game.correct
            ? game.wonToken
                ? '${_mine ? 'Tu gagnes' : '$_who gagne'} un jeton !'
                : 'Bonne réponse'
            : game.choice == null
                ? 'Temps écoulé'
                : 'Mauvaise réponse',
      };

  @override
  Widget build(BuildContext context) {
    final question = game.question;
    final board = _Board(session, room, game, mine: _mine);
    final questionPanel = question == null
        ? null
        : QuestionPanel(
            question: question,
            choice: game.choice,
            correct: game.correct,
            fact: game.fact,
            onAnswer: _mine && game.phase == 'question'
                ? (i) => session.act('answer', {'value': i})
                : null,
          );
    final picker = game.phase == 'pick' && _mine ? _Picker(session, game) : null;
    final tokens = _Tokens(room, game);
    final header = [
      Text(_status,
          textAlign: TextAlign.center,
          style: Q.h2.copyWith(color: Colors.white)),
      const SizedBox(height: 10),
      TimerBar(game),
      const SizedBox(height: 14),
    ];

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 880) {
        return PageBody(
          maxWidth: 1080,
          children: [
            ...header,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: board),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (questionPanel ?? picker case final panel?) ...[
                        panel,
                        const SizedBox(height: 16),
                      ],
                      tokens,
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      }
      // Sur téléphone, la question prend la place du plateau.
      return PageBody(
        children: [
          ...header,
          questionPanel ?? board,
          if (picker != null) ...[const SizedBox(height: 14), picker],
          const SizedBox(height: 16),
          tokens,
        ],
      );
    });
  }
}

class _Picker extends StatelessWidget {
  const _Picker(this.session, this.game);
  final Session session;
  final CourseView game;

  @override
  Widget build(BuildContext context) {
    final owned = game.tokens[game.current] ?? const <int>{};
    return Panel(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in game.themes)
            ActionChip(
              onPressed: () => session.act('pick', {'value': t.index}),
              avatar: Icon(t.icon, size: 18, color: Q.ink),
              label: Text(owned.contains(t.index)
                  ? '${t.label} (déjà gagné)'
                  : t.label),
              labelStyle: Q.small.copyWith(
                  color: Q.ink,
                  fontFamily: 'Bricolage',
                  fontWeight: FontWeight.w600),
              backgroundColor: owned.contains(t.index) ? Colors.white : t.color,
              side: BorderSide(color: t.color),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
        ],
      ),
    );
  }
}

/// Le plateau : 24 cases sur le tour d'une grille de 7 × 7.
class _Board extends StatelessWidget {
  const _Board(this.session, this.room, this.game, {required this.mine});
  final Session session;
  final RoomState room;
  final CourseView game;
  final bool mine;

  static (int, int) _cell(int i) => switch (i) {
        < 6 => (i, 0),
        < 12 => (6, i - 6),
        < 18 => (18 - i, 6),
        _ => (0, 24 - i),
      };

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(builder: (context, box) {
          final side = box.maxWidth / 7;
          final duration = MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 500);
          return Stack(
            children: [
              for (var i = 0; i < game.board.length; i++) _square(i, side),
              Positioned.fill(
                left: side * 1.2,
                top: side * 1.2,
                right: side * 1.2,
                bottom: side * 1.2,
                child: _center(),
              ),
              for (final p in room.players)
                if (game.positions[p.id] case final pos?)
                  _pawn(p, pos, side, duration),
            ],
          );
        }),
      );

  Widget _square(int i, double side) {
    final (x, y) = _cell(i);
    final cell = game.board[i];
    final theme = cell < 0 ? null : QuizTheme.values[cell];
    final target = game.targets.contains(i);
    final dimmed = game.targets.isNotEmpty && !target;
    return Positioned(
      left: x * side,
      top: y * side,
      width: side,
      height: side,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Semantics(
          label: theme?.label ?? 'Thème au choix',
          button: target && mine,
          child: Opacity(
            opacity: dimmed ? .45 : 1,
            child: Material(
              color: theme?.color ?? Q.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(side * .18),
                side: target
                    ? const BorderSide(color: Colors.white, width: 4)
                    : BorderSide.none,
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: target && mine
                    ? () => session.act('move', {'value': i})
                    : null,
                child: Icon(theme?.icon ?? Icons.star,
                    size: side * .46, color: Q.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pawn(PlayerInfo p, int pos, double side, Duration duration) {
    final (x, y) = _cell(pos);
    final here = [
      for (final o in room.players)
        if (game.positions[o.id] == pos) o.id,
    ];
    final n = here.indexOf(p.id);
    final size = side * (here.length == 1 ? .56 : .42);
    // Plusieurs pions sur une case : répartis en cercle.
    final angle = 2 * pi * n / here.length;
    final spread = here.length == 1 ? 0.0 : side * .24;
    return AnimatedPositioned(
      key: ValueKey(p.id),
      duration: duration,
      curve: Curves.easeInOut,
      left: x * side + (side - size) / 2 + cos(angle) * spread,
      top: y * side + (side - size) / 2 + sin(angle) * spread,
      child: IgnorePointer(child: Pawn(p, size: size, faded: !p.connected)),
    );
  }

  Widget _center() => FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            _Die(game.die),
            const SizedBox(height: 16),
            if (game.phase == 'roll' && mine)
              FilledButton(
                onPressed: () => session.act('roll'),
                child: const Text('Lancer le dé'),
              )
            else
              SizedBox(
                width: 200,
                child: Text(
                  switch (game.phase) {
                    'move' when mine => 'Touche une des deux cases encadrées',
                    _ => 'Objectif : ${game.goal} jetons différents',
                  },
                  textAlign: TextAlign.center,
                  style: Q.body.copyWith(color: Q.mint),
                ),
              ),
          ],
        ),
      );
}

class _Die extends StatelessWidget {
  const _Die(this.value);
  final int? value;

  static const _pips = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final pips = _pips[value] ?? const <int>[];
    return Semantics(
      label: value == null ? 'Dé pas encore lancé' : 'Dé : $value',
      child: Container(
        width: 92,
        height: 92,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: value == null ? Q.tableLight : Q.card,
          borderRadius: BorderRadius.circular(20),
        ),
        child: value == null
            ? const Icon(Icons.casino_outlined, size: 44, color: Q.mint)
            : Column(
                children: [
                  for (var r = 0; r < 3; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < 3; c++)
                            Expanded(
                              child: Center(
                                child: Container(
                                  width: 15,
                                  height: 15,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: pips.contains(r * 3 + c)
                                        ? Q.ink
                                        : Colors.transparent,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Les jetons gagnés par chacun.
class _Tokens extends StatelessWidget {
  const _Tokens(this.room, this.game);
  final RoomState room;
  final CourseView game;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final p in room.players)
            if (game.tokens[p.id] case final owned?)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Q.tableLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: p.id == game.current ? Q.gold : Q.tableLight,
                      width: 2),
                ),
                child: Row(
                  children: [
                    Pawn(p, size: 30, faded: !p.connected),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(p.name,
                              overflow: TextOverflow.ellipsis,
                              style: Q.strong.copyWith(color: Colors.white)),
                          Wrap(
                            spacing: 3,
                            runSpacing: 3,
                            children: [
                              for (final t in game.themes)
                                if (owned.contains(t.index))
                                  CircleAvatar(
                                    radius: 11,
                                    backgroundColor: t.color,
                                    child: Icon(t.icon,
                                        size: 13,
                                        color: Q.ink,
                                        semanticLabel: t.label),
                                  ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('${owned.length}/${game.goal}',
                        style: Q.strong.copyWith(color: Q.mint)),
                  ],
                ),
              ),
        ],
      );
}
