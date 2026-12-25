/// Thèmes de culture générale. L'ordre définit l'index envoyé aux clients.
enum QuizTheme {
  histoire('Histoire'),
  geographie('Géographie'),
  sciences('Sciences'),
  arts('Arts et littérature'),
  cinema('Cinéma et musique'),
  sport('Sport'),
  nature('Nature'),
  gastronomie('Gastronomie');

  const QuizTheme(this.label);
  final String label;
}

enum GameKind {
  eclair('Quiz éclair'),
  course('Course aux thèmes'),
  ordre('Le Juste Ordre');

  const GameKind(this.label);
  final String label;
}

enum GameLength {
  courte('Courte'),
  normale('Normale'),
  longue('Longue');

  const GameLength(this.label);
  final String label;
}
