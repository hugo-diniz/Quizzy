# Quizzy : conception

**But.** Jouer à plusieurs à des jeux de culture générale par thèmes, en
famille ou entre amis, dans la même pièce ou à distance.

**Choix.** Flutter pour l'appli (demandé). Le moteur et le serveur sont aussi
en Dart, dans `packages/quizzy_core` : le même code tourne dans le téléphone
de l'hôte en Wi-Fi et sur un serveur en ligne.

**Approches écartées.** Un service tiers (Firebase…) impose un compte et ne
marche pas sans Internet. Le pair-à-pair pur complique la triche et la
reconnexion sans rien apporter à 8 joueurs.

**Principes.**

- Le serveur fait autorité : il garde les bonnes réponses, le temps et les
  points. Une réponse n'est envoyée aux joueurs qu'au moment de la révéler.
- À chaque changement, chaque joueur reçoit l'état complet qu'il a le droit de
  voir. Une reconnexion se résume donc à renvoyer cet état.
- Aucune partie ne peut se bloquer : chaque phase a un temps limite, raccourci
  si le joueur attendu est déconnecté.
- Le code du salon indique où il se trouve : 4 lettres en ligne, 7 caractères
  en Wi-Fi (l'adresse locale de l'hôte, encodée).

**Hors périmètre de cette version.** Comptes, classement mondial, publication
sur les stores.
