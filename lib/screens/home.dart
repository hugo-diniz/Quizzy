import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quizzy_core/quizzy_core.dart';

import '../host/host.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen(this.session, {super.key});
  final Session session;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _name = TextEditingController(text: widget.session.name);
  final _code = TextEditingController();
  final _nameFocus = FocusNode();
  String? _nameError;

  Session get s => widget.session;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _go(Future<void> Function() action) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Choisis un pseudo pour jouer');
      _nameFocus.requestFocus();
      return;
    }
    await s.saveProfile(name: name);
    await action();
  }

  Future<void> _editServer() async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _ServerDialog(s.server),
    );
    if (value != null) await s.saveServer(value);
  }

  Future<void> _createOnline() async {
    if (Session.socketUrl(s.server) == null) await _editServer();
    if (!mounted || Session.socketUrl(s.server) == null) return;
    await _go(s.createOnline);
  }

  @override
  Widget build(BuildContext context) {
    final seat = s.savedSeat;
    return Scaffold(
      body: SafeArea(
        child: PageBody(
          maxWidth: 460,
          children: [
            const SizedBox(height: 28),
            const _Logo(),
            const SizedBox(height: 28),
            if (seat != null) ...[
              Panel(
                color: Q.gold,
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Ta place est gardée dans le salon '
                          '${seat.code}.', style: Q.strong),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: s.busy ? null : s.resume,
                      style: TextButton.styleFrom(
                          foregroundColor: Q.ink, textStyle: Q.strong),
                      child: const Text('Reprendre'),
                    ),
                    IconButton(
                      onPressed: s.busy ? null : s.forgetSeat,
                      icon: const Icon(Icons.close, color: Q.ink),
                      tooltip: 'Ignorer',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    focusNode: _nameFocus,
                    maxLength: Room.maxNameLength,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Ton pseudo',
                      counterText: '',
                      errorText: _nameError,
                    ),
                    onChanged: (_) {
                      if (_nameError != null) {
                        setState(() => _nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text('Ta couleur', style: Q.strong),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < playerColors.length; i++)
                        Expanded(
                          child: _Swatch(
                            index: i,
                            selected: s.avatar == i,
                            onTap: () => s.saveProfile(avatar: i),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Rejoindre une partie', style: Q.h2),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _code,
                          autocorrect: false,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [_UpperCase()],
                          maxLength: LanCode.length,
                          style: Q.h2.copyWith(letterSpacing: 3),
                          decoration: const InputDecoration(
                            labelText: 'Code du salon',
                            counterText: '',
                          ),
                          onSubmitted: (_) => _go(() => s.join(_code.text)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed:
                            s.busy ? null : () => _go(() => s.join(_code.text)),
                        child: const Text('Entrer'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Créer une partie',
                style: Q.h2.copyWith(color: Colors.white)),
            const SizedBox(height: 10),
            if (canHostLocally) ...[
              FilledButton.icon(
                onPressed: s.busy ? null : () => _go(s.createOnWifi),
                icon: const Icon(Icons.wifi),
                label: const Text('Sur le même Wi-Fi'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: s.busy ? null : _createOnline,
                icon: const Icon(Icons.public),
                label: const Text('En ligne, à distance'),
              ),
            ] else
              FilledButton(
                onPressed: s.busy ? null : _createOnline,
                child: const Text('Créer un salon'),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _editServer,
              style: TextButton.styleFrom(foregroundColor: Q.mint),
              child: Text(
                s.server.isEmpty
                    ? 'Serveur en ligne : à renseigner'
                    : 'Serveur en ligne : ${s.server}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(
              height: 4,
              child: s.busy
                  ? const LinearProgressIndicator(
                      color: Q.gold, backgroundColor: Q.tableLight)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Un bout de plateau : une case par thème.
          ExcludeSemantics(
            child: Row(
              children: [
                for (final t in QuizTheme.values)
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        margin: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: t.color,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(t.icon, size: 22, color: Q.ink),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Quizzy',
              style: Q.h1.copyWith(
                  fontSize: 60, letterSpacing: -2, color: Colors.white)),
          const SizedBox(height: 4),
          Text('Trois jeux de culture générale, de 1 à 8 joueurs.',
              style: Q.body.copyWith(color: Q.mint)),
        ],
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch(
      {required this.index, required this.selected, required this.onTap});
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: 'Couleur ${index + 1}',
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: playerColors[index],
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: selected ? Q.ink : Colors.transparent, width: 3),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 18, color: Q.ink)
                    : null,
              ),
            ),
          ),
        ),
      );
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog(this.initial);
  final String initial;

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    if (_text.text.trim().isNotEmpty && Session.socketUrl(_text.text) == null) {
      setState(() => _error = 'Cette adresse n\'est pas valide');
      return;
    }
    Navigator.pop(context, _text.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Serveur en ligne', style: Q.h2),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Tous les joueurs à distance doivent utiliser la même adresse.',
                style: Q.body),
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              autofocus: true,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                hintText: 'quizzy.exemple.fr',
                errorText: _error,
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(onPressed: _save, child: const Text('Enregistrer')),
        ],
      );
}

class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue a, TextEditingValue b) =>
      b.copyWith(text: b.text.toUpperCase());
}
