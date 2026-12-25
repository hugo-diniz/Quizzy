import 'dart:io';

import 'package:quizzy_core/quizzy_core.dart';
import 'package:quizzy_core/server.dart';

import '../session.dart';

const canHostLocally = true;

/// Fait tourner le serveur de jeu directement dans l'application.
class LocalHost {
  LocalHost._(this._server);
  final QuizzyServer _server;

  String get url => 'ws://127.0.0.1:${_server.port}/ws';

  static Future<LocalHost> start() async {
    final address = await _wifiAddress();
    if (address == null) {
      throw const SessionException(
          'Connecte cet appareil au Wi-Fi (ou active le partage de '
          'connexion) pour héberger une partie.');
    }
    final manager = RoomManager(fixedCode: LanCode.encode(address));
    try {
      return LocalHost._(await QuizzyServer.start(manager: manager));
    } on SocketException {
      manager.dispose();
      throw const SessionException(
          'Impossible d\'ouvrir la partie : le port '
          '${QuizzyServer.defaultPort} est déjà utilisé sur cet appareil.');
    }
  }

  Future<void> stop() => _server.close();

  /// L'adresse du réseau local, en écartant VPN et machines virtuelles.
  static Future<String?> _wifiAddress() async {
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    String? best;
    var bestScore = -1;
    for (final i in interfaces) {
      final name = i.name.toLowerCase();
      for (final a in i.addresses) {
        if (a.isLoopback || a.isLinkLocal) continue;
        var score = 0;
        if (a.address.startsWith('192.168.')) {
          score += 4;
        } else if (a.address.startsWith('10.') ||
            a.address.startsWith('172.')) {
          score += 2;
        }
        if (RegExp(r'^(wl|wi-?fi|en|eth|ap|swlan|bridge)').hasMatch(name)) {
          score += 3;
        }
        if (RegExp(r'tun|tap|ppp|docker|veth|vbox|vmnet|virtual|rmnet|pdp')
            .hasMatch(name)) {
          score = 0;
        }
        if (score > bestScore) {
          best = a.address;
          bestScore = score;
        }
      }
    }
    return bestScore > 0 ? best : null;
  }
}
