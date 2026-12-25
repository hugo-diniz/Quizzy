import 'dart:io';

import 'package:quizzy_core/quizzy_core.dart';
import 'package:quizzy_core/server.dart';

/// Usage : dart run bin/server.dart [dossier-web]
/// Le port vient de la variable PORT (8787 par défaut).
Future<void> main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ??
      QuizzyServer.defaultPort;
  final server = await QuizzyServer.start(
    manager: RoomManager(),
    port: port,
    webDir: args.isEmpty ? null : args.first,
  );
  stdout.writeln('Quizzy est prêt sur le port ${server.port}.');
}
