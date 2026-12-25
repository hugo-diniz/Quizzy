/// Convertit une adresse IPv4 en code de 7 caractères, et inversement.
///
/// En partie Wi-Fi, ce code suffit pour rejoindre l'hôte : personne n'a à
/// taper d'adresse IP. 32 bits d'adresse + 3 bits de contrôle = 7 × 5 bits.
abstract final class LanCode {
  /// Ni I, ni O, ni 0, ni 1 : ces caractères se confondent à l'écran.
  static const alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const length = 7;

  static String encode(String ipv4) {
    final parts = ipv4.split('.').map(int.parse).toList();
    if (parts.length != 4 || parts.any((p) => p < 0 || p > 255)) {
      throw FormatException('Adresse IPv4 invalide', ipv4);
    }
    // Multiplications plutôt que décalages : sur le web, les opérations
    // binaires de Dart sont limitées à 32 bits.
    var value = 0;
    for (final p in parts) {
      value = value * 256 + p;
    }
    value = value * 8 + _check(parts);
    final chars = List.filled(length, '');
    for (var i = length - 1; i >= 0; i--) {
      chars[i] = alphabet[value % 32];
      value = value ~/ 32;
    }
    return chars.join();
  }

  /// Renvoie l'adresse, ou `null` si le code est mal tapé.
  static String? decode(String code) {
    if (code.length != length) return null;
    var value = 0;
    for (final c in code.toUpperCase().split('')) {
      final digit = alphabet.indexOf(c);
      if (digit < 0) return null;
      value = value * 32 + digit;
    }
    final check = value % 8;
    value = value ~/ 8;
    final parts = List.filled(4, 0);
    for (var i = 3; i >= 0; i--) {
      parts[i] = value % 256;
      value = value ~/ 256;
    }
    return _check(parts) == check ? parts.join('.') : null;
  }

  static int _check(List<int> p) =>
      (p[0] + 3 * p[1] + 5 * p[2] + 7 * p[3]) % 8;
}
