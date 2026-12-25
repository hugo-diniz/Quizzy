import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen(this.session, this.room, {super.key});
  final Session session;
  final RoomState room;

  String get _title {
    final winners = room.results.where((r) => r.rank == 1).toList();
    if (room.results.length == 1) return 'Partie terminée';
    if (winners.length > 1) return 'Égalité en tête !';
    return winners.single.player.id == room.you
        ? 'Tu as gagné !'
        : '${winners.single.player.name} gagne !';
  }

  @override
  Widget build(BuildContext context) => PageBody(
        children: [
          const SizedBox(height: 20),
          Text(_title,
              textAlign: TextAlign.center,
              style: Q.h1.copyWith(fontSize: 40, color: Colors.white)),
          const SizedBox(height: 24),
          for (final r in room.results)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                color: r.rank == 1 ? Q.gold : Q.card,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    SizedBox(
                        width: 34, child: Text('${r.rank}', style: Q.h1)),
                    Pawn(r.player, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.player.name,
                              overflow: TextOverflow.ellipsis, style: Q.h2),
                          Text(r.detail, style: Q.strong),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (room.isHost) ...[
            FilledButton(
                onPressed: session.start, child: const Text('Rejouer')),
            const SizedBox(height: 10),
            OutlinedButton(
                onPressed: session.backToLobby,
                child: const Text('Changer de jeu')),
          ] else
            Text(
              '${room.player(room.host)?.name ?? 'L\'hôte'} peut relancer '
              'une partie.',
              textAlign: TextAlign.center,
              style: Q.body.copyWith(color: Q.mint),
            ),
        ],
      );
}
