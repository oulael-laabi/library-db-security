# Preuves — Phase 3 : Authentification

Responsable : Membre 3
Environnement : VM du labo (Ubuntu 24.04, MySQL 8, PHP 8)

## Préparer l'application

```bash
cp app/config/config.example.php app/config/config.php   # aucun mot de passe dedans
bash scripts/set_app_passwords.sh                       # si pas déjà fait (P2)
php -S localhost:8000 -t app/public                     # dans un 2e terminal
```

Le serveur PHP intégré tourne avec ton utilisateur : il peut lire `config/db_accounts.env` (droits 600).
Avec Apache, l'utilisateur `www-data` doit pouvoir le lire :
`sudo chgrp www-data config/db_accounts.env && chmod 640 config/db_accounts.env`.

## Produire la preuve texte

```bash
bash scripts/test_auth.sh | tee evidence/P03_authentification/p3_auth_tests.txt
```

Résultat attendu : **25 PASS, 0 FAIL**.

## p3_auth_tests.txt — ce que chaque bloc démontre

| Bloc | Test | Résultat attendu |
|---|---|---|
| 1 | Pages protégées sans session | 302 vers `login.php` |
| 2 | En-têtes HTTP et cookie | `HttpOnly`, `SameSite=Strict`, CSP, `X-Frame-Options: DENY` |
| 3 | POST sans jeton CSRF ; `GET logout.php` | 400 ; 405 |
| 4 | Compte existant vs inexistant | Même message « Identifiants invalides. » |
| 5 | `' OR '1'='1' -- ` comme nom d'utilisateur | Refusé (requête préparée) |
| 6 | Connexion réussie | Redirection + identifiant de session **changé** |
| 7 | Auditeur sur `admin.php`, `members.php` | 403 |
| 8 | Après déconnexion | Plus d'accès au tableau de bord |
| 9 | Adhérent sur `members.php` ; comptable (`f.idrissi`) sur `books.php` | 403 |
| 10 | 5 mauvais mots de passe | `failed_attempts = 5`, `locked_until` rempli, bon mot de passe refusé |
| 11 | Contenu de `password_hash` | Uniquement des hash `$2y$...`, aucun mot de passe en clair |

## Captures d'écran à ajouter

| Fichier | Contenu |
|---|---|
| `01_login_erreur.png` | Page de connexion avec « Identifiants invalides. » |
| `02_cookie_httponly.png` | F12 > Application > Cookies : `LIBSESSID` HttpOnly + SameSite Strict |
| `03_verrouillage.png` | `SELECT username, failed_attempts, locked_until FROM users` après 5 échecs |
| `04_admin_403.png` | Un bibliothécaire qui ouvre `admin.php` |
| `05_admin_comptes.png` | `admin.php` : liste des comptes sans aucun hash |
| `06_membre_mes_emprunts.png` | `loans.php` connecté en adhérent : seulement ses emprunts |
