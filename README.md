# TP6-2 — EMSI Connect avec Supabase

## I — Comprendre Supabase

Supabase est un BaaS basé sur PostgreSQL. Supabase Auth identifie l’utilisateur et PostgreSQL stocke les tâches dans une table. Les politiques RLS vérifient que la session peut accéder à chaque ligne.

## II — Connecter le projet Web (étapes 1 à 6)

La copie du TP5-2 se trouve dans `EMSI_Connect_Supabase` sur le Bureau. Le fichier `supabase/web_config.json` contient l’URL et la clé publique de ton projet. `main.dart` lit ces deux paramètres et initialise le client Supabase.

```powershell
flutter run -d chrome --dart-define-from-file=supabase/web_config.json
```

## III — Authentification (étapes 7 à 12)

L’inscription appelle `signUp` et enregistre le nom dans la métadonnée `full_name`. Le fournisseur Email est actif et la confirmation par e-mail est requise sur ton projet. Confirme le compte via le lien reçu, puis connecte-toi avec `signInWithPassword`. Vérifie le compte dans **Authentication → Users**.

Le `StreamBuilder` écoute `onAuthStateChange`. Une session ouvre l’accueil et donne au profil et au menu l’accès au nom et à l’e-mail. Après `signOut()`, le même flux affiche l’écran de connexion.

## IV — Tâches et Realtime (étapes 13 à 18)

Exécute [01_tasks.sql](supabase/01_tasks.sql) dans **SQL Editor**. Le script crée la table, ses quatre politiques RLS et ajoute `tasks` à la publication `supabase_realtime`. La clé étrangère `user_id` identifie le propriétaire.

Dans **Mes tâches**, Flutter utilise `insert`, `update` et `delete`. Le flux `stream(primaryKey: ['id'])` charge les lignes du compte, puis reçoit les changements Realtime. Pour vérifier le tout, ajoute, modifie, coche puis supprime une tâche. Modifie ensuite une tâche depuis le Dashboard, avec la page ouverte, et vérifie que l’écran se met à jour. Connecte-toi avec un deuxième compte pour vérifier l’isolation des données.

## V — Conversations et messages (étapes 19 à 21)

Exécute [02_conversations.sql](supabase/02_conversations.sql) dans **SQL Editor**. Une conversation appartient à un utilisateur. Un message appartient à une conversation et son rôle vaut `user` ou `assistant`. La politique des messages vérifie le propriétaire de la conversation. Ces tables préparent le TP7.

## VII — Questions de synthèse

1. Dans un backend classique, l’équipe implémente et exploite ses propres services. Un BaaS fournit des services prêts à intégrer comme Auth et les API de données.
2. Firebase Auth et Supabase Auth gèrent les comptes et les sessions. Flutter utilise ici `signInWithEmailAndPassword` avec Firebase et `signInWithPassword` avec Supabase.
3. Firestore stocke des documents dans des collections. PostgreSQL stocke des lignes dans des tables au schéma défini par SQL.
4. Firestore représente les relations par des identifiants ou des références de documents. PostgreSQL peut les imposer par des clés étrangères.
5. Les Security Rules autorisent les opérations sur les documents Firestore. Les politiques RLS filtrent les lignes que PostgreSQL autorise à lire ou à modifier.
6. Une clé `service_role` peut contourner RLS. Le code Flutter Web est accessible dans le navigateur, où seule la clé publique est prévue.
7. `FutureBuilder` attend le résultat d’une opération ponctuelle. `StreamBuilder` peut reconstruire l’interface pour chaque événement reçu.
8. Exemple d’avis à personnaliser après les essais. La connexion initiale de Supabase m’a semblé plus simple avec une URL, une clé et un SDK. Sa partie données demande de comprendre SQL, les clés étrangères et RLS.
9. Supabase est retenu pour les relations entre utilisateurs, conversations et messages, son intégration avec FastAPI et la possibilité d’utiliser pgvector si la suite du projet en a besoin.
10. `conversations` organise les échanges par utilisateur. `messages` conserve leur contenu, leur ordre temporel et le rôle de leur auteur.
