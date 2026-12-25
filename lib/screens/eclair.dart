import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class EclairScreen extends StatelessWidget {
  const EclairScreen(this.session, this.room, this.game, {super.key});
  final Session session;
  final RoomState room;
  final EclairView game;

  @override
  Widget build(BuildContext context) {
    final question = game.question;
    if (question == null) {
      return PageBody(
        children: [
          const SizedBox(height: 120),
          Text('Prêts ?',
              textAlign: TextAlign.center,
              style: Q.h1.copyWith(fontSize: 56, color: Colors.white)),
          const SizedBox(height: 10),
          Text('${game.count} questions arrivent.',
              textAlign: TextAlign.center,
              style: Q.body.copyWith(color: Q.mint)),
          const SizedBox(height: 28),
          TimerBar(game),
        ],
      );
    }

    final revealed = game.phase == 'reveal';
    final voters = <int, List<PlayerInfo>>{};
    game.choices.forEach((id, choice) {
      final p = room.player(id);
      if (p != null) voters.putIfAbsent(choice, () => []).add(p);
    });

    return PageBody(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Question ${game.index + 1} sur ${game.count}',
                  style: Q.strong.copyWith(color: Colors.white)),
            ),
            Text(_status(revealed), style: Q.strong.copyWith(color: Q.gold)),
          ],
        ),
        const SizedBox(height: 10),
        TimerBar(game),
        const SizedBox(height: 14),
        QuestionPanel(
          question: question,
          choice: game.choice,
          correct: game.correct,
          fact: game.fact,
          voters: voters,
          onAnswer: revealed || game.choice != null
              ? null
              : (i) => session.act('answer', {'choice': i}),
        ),
        const SizedBox(height: 16),
        _Scores(room, game),
      ],
    );
  }

  String _status(bool revealed) {
    if (revealed) {
      final gain = game.gains[room.you];
      if (gain != null) return '+$gain points';
      return game.choice == null ? 'Temps écoulé' : 'Raté';
    }
    return game.choice == null ? '' : 'Réponse envoyée';
  }
}

class _Scores extends StatelessWidget {
  const _Scores(this.room, this.game);
  final RoomState room;
  final EclairView game;

  @override
  Widget build(BuildContext context) {
    final players = room.players
        .where((p) => game.scores.containsKey(p.id))
        .toList()
      ..sort((a, b) => game.scores[b.id]!.compareTo(game.scores[a.id]!));
    return Column(
      children: [
        for (final p in players)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Pawn(p, size: 30, faded: !p.connected),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(p.name,
                      overflow: TextOverflow.ellipsis,
                      style: Q.strong.copyWith(color: Colors.white)),
                ),
                if (game.phase == 'question' && game.answered.contains(p.id))
                  const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: Icon(Icons.check_circle,
                        size: 20, color: Q.gold, semanticLabel: 'A répondu'),
                  ),
                if (game.gains[p.id] case final gain?)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text('+$gain',
                        style: Q.strong.copyWith(color: Q.gold)),
                  ),
                Text('${game.scores[p.id]}',
                    style: Q.h2.copyWith(
                        color: Colors.white,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ],
            ),
          ),
      ],
    );
  }
}
