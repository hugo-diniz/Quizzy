import 'package:flutter/material.dart';
import 'package:quizzy_core/quizzy_core.dart';

import 'models.dart';
import 'theme.dart';

/// Une carte claire posée sur le tapis.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding, this.color});
  final Widget child;
  final EdgeInsets? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding ?? const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: color ?? Q.card,
          borderRadius: BorderRadius.circular(20),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Q.ink),
          child: child,
        ),
      );
}

/// Contenu centré, défilant, à largeur de lecture confortable.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 560});
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
}

/// Le pion d'un joueur : sa couleur et son initiale.
class Pawn extends StatelessWidget {
  const Pawn(this.player, {super.key, this.size = 36, this.faded = false});
  final PlayerInfo player;
  final double size;
  final bool faded;

  @override
  Widget build(BuildContext context) => Semantics(
        label: player.name,
        excludeSemantics: true,
        child: Opacity(
          opacity: faded ? .4 : 1,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: playerColors[player.avatar % playerColors.length],
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: size / 14),
            ),
            child: Text(
              player.name.characters.first.toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                  fontSize: size * .46,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: Q.ink),
            ),
          ),
        ),
      );
}

class ThemeTag extends StatelessWidget {
  const ThemeTag(this.theme, {super.key});
  final QuizTheme theme;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: theme.color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(theme.icon, size: 16, color: Q.ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(theme.label,
                  overflow: TextOverflow.ellipsis,
                  style: Q.small.copyWith(
                      color: Q.ink, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// Barre qui se vide jusqu'à l'échéance de la phase.
class TimerBar extends StatefulWidget {
  const TimerBar(this.view, {super.key});
  final GameView view;

  @override
  State<TimerBar> createState() => _TimerBarState();
}

class _TimerBarState extends State<TimerBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TimerBar old) {
    super.didUpdateWidget(old);
    if (old.view != widget.view) _sync();
  }

  void _sync() {
    final total = widget.view.total.inMilliseconds;
    final left = widget.view.deadline.difference(DateTime.now());
    if (total <= 0 || left.isNegative) {
      _c.value = 0;
      return;
    }
    _c.value = (left.inMilliseconds / total).clamp(0, 1).toDouble();
    _c.animateTo(0, duration: left);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => LinearProgressIndicator(
                value: _c.value,
                backgroundColor: Q.tableLight,
                color: _c.value < .25 ? Q.wrong : Q.gold,
              ),
            ),
          ),
        ),
      );
}

/// Question et réponses, communes au Quiz éclair et à la Course.
class QuestionPanel extends StatelessWidget {
  const QuestionPanel({
    super.key,
    required this.question,
    required this.onAnswer,
    this.choice,
    this.correct,
    this.fact,
    this.voters = const {},
  });

  final QuestionView question;

  /// `null` quand ce joueur ne peut pas (ou plus) répondre.
  final void Function(int index)? onAnswer;
  final int? choice;

  /// Connu seulement une fois la réponse révélée.
  final int? correct;
  final String? fact;
  final Map<int, List<PlayerInfo>> voters;

  @override
  Widget build(BuildContext context) => Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
                alignment: Alignment.centerLeft,
                child: ThemeTag(question.theme)),
            const SizedBox(height: 14),
            Text(question.text, style: Q.h2.copyWith(fontSize: 22)),
            const SizedBox(height: 18),
            for (var i = 0; i < question.options.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _Option(
                letter: 'ABCD'[i],
                text: question.options[i],
                picked: choice == i,
                correct: correct == null ? null : correct == i,
                voters: voters[i] ?? const [],
                onTap: onAnswer == null ? null : () => onAnswer!(i),
              ),
            ],
            if (correct != null && fact != null) ...[
              const SizedBox(height: 14),
              Text(fact!, style: Q.body.copyWith(color: Q.inkSoft)),
            ],
          ],
        ),
      );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.letter,
    required this.text,
    required this.picked,
    required this.correct,
    required this.voters,
    required this.onTap,
  });
  final String letter;
  final String text;
  final bool picked;
  final bool? correct;
  final List<PlayerInfo> voters;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color edge) = switch ((correct, picked)) {
      (true, _) => (Q.right, Q.right),
      (false, true) => (Q.wrong, Q.wrong),
      (null, true) => (Q.gold, Q.ink),
      _ => (Colors.white, Q.cardEdge),
    };
    final icon = switch ((correct, picked)) {
      (true, _) => Icons.check,
      (false, true) => Icons.close,
      _ => null,
    };
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: edge, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 26,
                  child: icon == null
                      ? Text(letter,
                          style: Q.strong.copyWith(
                              color: picked ? Q.ink : Q.inkSoft,
                              fontWeight: FontWeight.w800))
                      : Icon(icon, size: 20, color: Q.ink),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text, style: Q.strong.copyWith(color: Q.ink)),
                      if (voters.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 3,
                          runSpacing: 3,
                          children: [
                            for (final v in voters) Pawn(v, size: 24),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context,
    {required String title, required String text, required String yes}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: Q.h2),
      content: Text(text, style: Q.body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Rester')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true), child: Text(yes)),
      ],
    ),
  );
  return answer ?? false;
}
