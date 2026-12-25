// Génère les dossiers Android, iOS, web et bureau, puis règle les
// autorisations réseau dont Quizzy a besoin.
//
// Usage, à la racine du projet : dart run tool/preparer.dart
import 'dart:io';

Future<void> main() async {
  final result = await Process.start(
    'flutter',
    [
      'create',
      '--project-name=quizzy',
      '--org=io.github.hugodiniz',
      '--platforms=android,ios,web,windows,macos,linux',
      '.',
    ],
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  if (await result.exitCode != 0) exit(1);

  // Test d'exemple de Flutter, sans rapport avec Quizzy.
  final sample = File('test/widget_test.dart');
  if (sample.existsSync()) sample.deleteSync();

  patch('android/app/src/main/AndroidManifest.xml', {
    'android.permission.INTERNET': (s) => s.replaceFirst('<application',
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application'),
    'android:label="Quizzy"': (s) =>
        s.replaceFirst('android:label="quizzy"', 'android:label="Quizzy"'),
  });
  patch('ios/Runner/Info.plist', {
    'NSLocalNetworkUsageDescription': (s) => s.replaceFirst('<dict>',
        '<dict>\n\t<key>NSLocalNetworkUsageDescription</key>\n\t<string>Quizzy utilise le Wi-Fi pour jouer avec les appareils proches.</string>'),
  });
  for (final name in ['DebugProfile', 'Release']) {
    patch('macos/Runner/$name.entitlements', {
      for (final side in ['server', 'client'])
        'com.apple.security.network.$side': (s) => s.replaceFirst('<dict>',
            '<dict>\n\t<key>com.apple.security.network.$side</key>\n\t<true/>'),
    });
  }
  patch('web/index.html', {
    '<html lang="fr"': (s) =>
        s.replaceFirst(RegExp(r'<html[^>]*>'), '<html lang="fr">'),
    '<title>Quizzy</title>': (s) => s.replaceFirst(
        RegExp(r'<title>.*</title>'), '<title>Quizzy</title>'),
  });
  stdout.writeln('Quizzy est prêt : lance « flutter run ».');
}

/// Applique chaque modification si son repère est absent du fichier.
void patch(String path, Map<String, String Function(String)> edits) {
  final file = File(path);
  var text = file.readAsStringSync();
  edits.forEach((marker, edit) {
    if (text.contains(marker)) return;
    text = edit(text);
    if (!text.contains(marker)) {
      stderr.writeln('$path : « $marker » n\'a pas pu être ajouté.');
      exit(1);
    }
  });
  file.writeAsStringSync(text);
}
