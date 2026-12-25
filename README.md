# Quizzy

Trois jeux de culture générale en français, de 1 à 8 joueurs, en Wi-Fi ou à
distance. Appli Flutter, serveur en Dart.

- **Quiz éclair** : tout le monde répond en même temps, la vitesse paie.
- **Course aux thèmes** : un plateau, un dé, un jeton à gagner par thème.
- **Le Juste Ordre** : replacer des événements sur une frise chronologique.

160 questions sur 8 thèmes et 106 événements datés.

## Installer

Il faut [Flutter](https://docs.flutter.dev/get-started/install) 3.27 ou plus.

```sh
dart run tool/preparer.dart   # une seule fois : crée android/, ios/, web/…
flutter run
```

Ajoute ensuite les dossiers créés à la repo.

## Jouer dans la même pièce

1. Tous les appareils sont sur le même Wi-Fi (ou le partage de connexion de
   l'un d'eux).
2. L'hôte touche **Sur le même Wi-Fi**. Un code de 7 caractères s'affiche.
3. Les autres entrent ce code dans l'appli.

La partie tourne sur l'appareil de l'hôte : il doit garder Quizzy ouvert. Les
Wi-Fi publics empêchent souvent les appareils de se voir ; un partage de
connexion règle le problème.

## Jouer à distance

Il faut un serveur en ligne. Le `Dockerfile` contient le serveur et la version
web, et marche chez tout hébergeur qui accepte Docker et les WebSockets :

```sh
docker build -t quizzy .
docker run -p 8787:8787 quizzy    # puis http://localhost:8787
```

Dans l'appli, touche **Serveur en ligne** et entre son adresse, ou intègre-la
à la compilation :

```sh
flutter build apk --dart-define=QUIZZY_SERVER=https://quizzy.exemple.fr
```

Les salons sont gardés en mémoire : lance une seule instance, et un redémarrage
ferme les parties en cours.

## Ajouter des questions

Dans `packages/quizzy_core/lib/src/data/questions.dart`, copie une ligne :

```dart
Question('Énoncé ?', 'Bonne réponse', ['Faux', 'Faux', 'Faux'], 'Anecdote facultative.'),
```

Les événements du Juste Ordre sont dans `events.dart`, au même endroit.

## Publier une version Android

Dans GitHub : **Actions → Release → Run workflow**, puis entre un numéro de
version. L'APK apparaît dans les releases quelques minutes plus tard.

## Tester

```sh
flutter test
cd packages/quizzy_core && dart test
```

La conception est décrite dans [docs/conception.md](docs/conception.md). La
police Bricolage Grotesque est sous licence OFL (`assets/fonts/OFL.txt`).
