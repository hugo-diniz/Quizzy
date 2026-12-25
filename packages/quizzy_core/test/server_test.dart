import 'dart:convert';
import 'dart:io';

import 'package:quizzy_core/quizzy_core.dart';
import 'package:quizzy_core/server.dart';
import 'package:test/test.dart';

void main() {
  test('vrai serveur : partie par WebSocket, fichiers web protégés', () async {
    final dir = await Directory.systemTemp.createTemp('quizzy');
    final web = await Directory('${dir.path}/web').create();
    await File('${web.path}/index.html').writeAsString('accueil');
    await File('${dir.path}/secret.txt').writeAsString('secret');
    final server = await QuizzyServer.start(
        manager: RoomManager(), port: 0, webDir: web.path);
    addTearDown(() async {
      await server.close();
      await dir.delete(recursive: true);
    });

    final http = HttpClient();
    Future<int> status(String path) async {
      final r = await (await http.openUrl(
              'GET', Uri.parse('http://127.0.0.1:${server.port}$path')))
          .close();
      await r.drain<void>();
      return r.statusCode;
    }

    expect(await status('/'), 200);
    expect(await status('/health'), 200);
    expect(await status('/absent.js'), 404);
    expect(await status('/%2e%2e/secret.txt'), 404);
    expect(await status('/..%2fsecret.txt'), 404);

    final ws =
        await WebSocket.connect('ws://127.0.0.1:${server.port}/ws');
    final messages = ws.map((e) => jsonDecode(e as String) as Map).asBroadcastStream();
    final state = messages.firstWhere((m) => m['t'] == 'state');
    ws.add(jsonEncode({'t': 'create', 'name': 'Léa'}));
    expect(((await state)['players'] as List).single['name'], 'Léa');
    await ws.close();
    http.close(force: true);
  });
}
