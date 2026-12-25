import 'package:quizzy_core/quizzy_core.dart';
import 'package:test/test.dart';

void main() {
  test('chaque thème a 20 questions valides et sans doublon', () {
    final seen = <String>{};
    for (final theme in QuizTheme.values) {
      final questions = questionBank[theme]!;
      expect(questions, hasLength(greaterThanOrEqualTo(20)));
      for (final q in questions) {
        expect(seen.add(q.text), isTrue, reason: 'doublon : ${q.text}');
        expect(q.wrong, hasLength(3), reason: q.text);
        expect({q.answer, ...q.wrong}, hasLength(4), reason: q.text);
      }
    }
  });

  test('assez d\'événements pour 8 joueurs en partie longue', () {
    expect(historicalEvents.length, greaterThan(8 * 7 + 20));
    expect({for (final e in historicalEvents) e.title},
        hasLength(historicalEvents.length));
  });

  test('le code Wi-Fi redonne l\'adresse et rejette les erreurs', () {
    for (final ip in ['192.168.1.42', '10.0.0.1', '255.255.255.255', '0.0.0.0']) {
      expect(LanCode.decode(LanCode.encode(ip)), ip);
    }
    expect(LanCode.decode('ABC'), isNull);
    expect(LanCode.decode('0000000'), isNull);
    final code = LanCode.encode('192.168.1.42');
    final last = LanCode.alphabet.indexOf(code[6]);
    final typo = code.substring(0, 6) + LanCode.alphabet[last ^ 1];
    expect(LanCode.decode(typo), isNull);
  });
}
