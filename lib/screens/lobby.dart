import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quizzy_core/quizzy_core.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class LobbyScreen extends StatelessWidget {
  const LobbyScreen(this.session, this.room, {super.key});
  final Session session;
  final RoomState room;

  @override
  Widget build(BuildContext context) {
    final host = room.player(room.host);
    return PageBody(
      children: [
        _CodeCard(room.code),
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Joueurs (${room.players.length}/${Room.maxPlayers})',
                  style: Q.h2),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  for (final p in room.players)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Pawn(p, size: 32, faded: !p.connected),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            p.id == room.you ? '${p.name} (toi)' : p.name,
                            overflow: TextOverflow.ellipsis,
                            style: Q.strong,
                          ),
                        ),
                        if (p.id == room.host) ...[
                          const SizedBox(width: 6),
                          Text('hôte',
                              style: Q.small.copyWith(color: Q.inkSoft)),
                        ],
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(child: _Settings(session, room)),
        const SizedBox(height: 18),
        if (room.isHost)
          FilledButton(
            onPressed: session.start,
            child: Text(room.players.length == 1
                ? 'Commencer en solo'
                : 'Commencer la partie'),
          )
        else
          Text('${host?.name ?? 'L\'hôte'} va lancer la partie.',
              textAlign: TextAlign.center,
              style: Q.body.copyWith(color: Q.mint)),
      ],
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard(this.code);
  final String code;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            code.length == LanCode.length
                ? 'Code à entrer, sur le même Wi-Fi'
                : 'Code à entrer pour rejoindre',
            style: Q.body.copyWith(color: Q.mint),
          ),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Code copié')));
              }
            },
            child: Semantics(
              label: 'Code ${code.split('').join(' ')}. Appuyer pour copier',
              excludeSemantics: true,
              button: true,
              child: FittedBox(
                child: Row(
                  children: [
                    for (final c in code.split(''))
                      Container(
                        width: 50,
                        height: 62,
                        margin: const EdgeInsets.all(3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Q.gold,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(c,
                            style: Q.h1.copyWith(fontSize: 36, color: Q.ink)),
                      ),
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.copy, color: Q.mint),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      );
}

class _Settings extends StatelessWidget {
  const _Settings(this.session, this.room);
  final Session session;
  final RoomState room;

  static const _pitch = {
    GameKind.eclair: 'Tous en même temps, les plus rapides marquent plus.',
    GameKind.course: 'Un plateau, un dé, un jeton à gagner par thème.',
    GameKind.ordre: 'Replace les événements sur la frise du temps.',
  };
  static const _icons = {
    GameKind.eclair: Icons.bolt,
    GameKind.course: Icons.casino,
    GameKind.ordre: Icons.timeline,
  };

  String _lengthDetail(GameLength l) => switch (room.kind) {
        GameKind.eclair => switch (l) {
            GameLength.courte => '8 questions',
            GameLength.normale => '12 questions',
            GameLength.longue => '20 questions',
          },
        GameKind.course => switch (l) {
            GameLength.courte => '3 jetons',
            GameLength.normale => '5 jetons',
            GameLength.longue => 'Tous les jetons',
          },
        GameKind.ordre => switch (l) {
            GameLength.courte => '3 cartes',
            GameLength.normale => '5 cartes',
            GameLength.longue => '7 cartes',
          },
      };

  void _toggle(QuizTheme t) {
    final next = room.themes.contains(t)
        ? room.themes.where((x) => x != t).toList()
        : [...room.themes, t];
    if (next.isNotEmpty) session.configure(themes: next);
  }

  @override
  Widget build(BuildContext context) {
    final host = room.isHost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(host ? 'Choisis le jeu' : 'Le jeu', style: Q.h2),
        const SizedBox(height: 10),
        for (final k in GameKind.values)
          if (host || k == room.kind)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Choice(
                selected: k == room.kind,
                onTap: host ? () => session.configure(kind: k) : null,
                child: Row(
                  children: [
                    Icon(_icons[k], color: Q.ink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(k.label, style: Q.strong),
                          Text(_pitch[k]!, style: Q.small),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 10),
        const Text('Durée', style: Q.h2),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final l in GameLength.values)
              if (host || l == room.length) ...[
                if (host && l.index > 0) const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    selected: l == room.length,
                    onTap: host ? () => session.configure(length: l) : null,
                    child: Column(
                      children: [
                        Text(l.label, style: Q.strong),
                        Text(_lengthDetail(l),
                            textAlign: TextAlign.center, style: Q.small),
                      ],
                    ),
                  ),
                ),
              ],
          ],
        ),
        const SizedBox(height: 18),
        const Text('Thèmes', style: Q.h2),
        const SizedBox(height: 10),
        if (room.kind == GameKind.ordre)
          Text('Ce jeu mélange les événements de tous les thèmes.',
              style: Q.body.copyWith(color: Q.inkSoft))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in QuizTheme.values)
                if (host || room.themes.contains(t))
                  FilterChip(
                    label: Text(t.label),
                    avatar: Icon(t.icon, size: 18, color: Q.ink),
                    labelStyle: Q.small.copyWith(
                        color: Q.ink,
                        fontFamily: 'Bricolage',
                        fontWeight: FontWeight.w600),
                    selected: room.themes.contains(t),
                    showCheckmark: false,
                    onSelected: host ? (_) => _toggle(t) : null,
                    selectedColor: t.color,
                    disabledColor: t.color,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                        color: room.themes.contains(t) ? t.color : Q.cardEdge),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
            ],
          ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(
      {required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        selected: selected,
        child: Material(
          color: selected ? Q.gold : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: selected ? Q.gold : Q.cardEdge, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: child,
            ),
          ),
        ),
      );
}
