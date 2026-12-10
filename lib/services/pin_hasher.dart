import 'dart:math';

class PinHasher {
  static String generateSalt() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String hashPin(String pin, String salt) {
    final input = '$salt:$pin:$salt';
    var h1 = 0x811c9dc5;
    var h2 = 0x01000193;
    var h3 = 0x12345678;
    var h4 = 0x9e3779b9;
    for (final c in input.codeUnits) {
      h1 = ((h1 ^ c) * 16777619) & 0xFFFFFFFF;
      h2 = ((h2 + c) * 2654435761) & 0xFFFFFFFF;
      h3 = ((h3 ^ (c << 3)) * 2166136261) & 0xFFFFFFFF;
      h4 = ((h4 + (c << 7)) * 1103515245 + 12345) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}'
        '${h2.toRadixString(16).padLeft(8, '0')}'
        '${h3.toRadixString(16).padLeft(8, '0')}'
        '${h4.toRadixString(16).padLeft(8, '0')}';
  }

  static bool verify(String pin, String salt, String expectedHash) {
    return hashPin(pin, salt) == expectedHash;
  }
}