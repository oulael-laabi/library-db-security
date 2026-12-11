# Library Management System — Database Security Project

Projet de groupe, cours Data Security (IA-4A, S7).
Système de gestion de bibliothèque sécurisé : PHP + MySQL 8, sur la VM du labo (Ubuntu 24.04, MySQL lié à 127.0.0.1:3306).

## Équipe

| Membre | Rôle | Phases |
|---|---|---|
| Membre 1 | Architecte BD + intégration (coordination) | P1, évaluation finale, rapport |
| Membre 2 | Contrôle d'accès + durcissement | P2, P9 |
| Membre 3 | Authentification + squelette PHP | P3 |
| Membre 4 | Sécurité applicative + attaquant | P4, P5, threat model, P10 (attaque) |
| Membre 5 | Chiffrement + sauvegarde | P6, P8 |
| Membre 6 | Audit + investigation | P7, P10 (enquête) |

## Structure

```
sql/        Scripts SQL numérotés, à exécuter dans l'ordre
app/        Application PHP
  config/     config.example.php (copier en config.php, non commité)
  includes/   db.php, auth.php, crypto.php, audit.php
  public/     Pages de l'application
  vulnerable/ Page volontairement vulnérable (P4, labo uniquement)
scripts/    Sauvegarde, restauration, durcissement, simulation d'incident
config/     Configuration MySQL durcie
evidence/   Preuves par phase (captures + sorties commentées)
docs/       Rapport (une section par fichier), ERD, incident
backups/    Sauvegardes générées (non commitées)
keys/       Clés de chiffrement (non commitées)
logs/       Logs générés (non commités)
```

## Installation

### Prérequis

- VM du labo : Ubuntu 24.04 avec **MySQL 8.0.16 ou plus** (testé sur 8.0.46). Avant 8.0.16, MySQL ignore les contraintes `CHECK`.
- Pour l'application : Apache + PHP avec l'extension MySQL :
  ```bash
  sudo apt install apache2 php libapache2-mod-php php-mysql
  ```

### 1. Récupérer le projet

```bash
git clone https://github.com/oulael-laabi/library-db-security.git
cd library-db-security
```

Le dépôt est privé : il faut avoir accepté l'invitation GitHub. Au clone, le *Password* demandé est un **token** (https://github.com/settings/tokens, case `repo` cochée), pas le mot de passe GitHub.

### 2. Créer la base et les données de test

```bash
sudo mysql < sql/01_create_db.sql
sudo mysql -e "USE library_db; SHOW TABLES;"
```

Résultat attendu : 9 tables (22 users, 20 members, 30 books, 57 copies, 64 loans, 7 reservations, 17 fines, 9 payments). Le script supprime et recrée `library_db` : on peut le relancer à tout moment pour repartir d'un état propre.

### 3. Appliquer les scripts de sécurité, dans l'ordre

```bash
for f in sql/0*.sql; do echo "== $f"; sudo mysql < "$f"; done
sudo mysql < sql/99_privilege_tests.sql
```

`02` rôles et comptes (P2) → `03` vues de moindre privilège (P2) → `04` chiffrement (P6) → `05` audit (P7) → `06` requêtes de détection (P7/P10) → `99` tests de privilèges.

Puis donner un mot de passe aux comptes MySQL de l'application et vérifier les privilèges :

```bash
bash scripts/set_app_passwords.sh   # écrit config/db_accounts.env (600, jamais commité)
bash scripts/test_privileges.sh     # attendu : 39 PASS, 0 FAIL
bash scripts/demo_grant_revoke.sh   # démo GRANT / REVOKE vue depuis app_member
```

L'application utilise **un compte MySQL par rôle** : `app_auth` pour le login, puis `app_admin`, `app_librarian`, `app_accountant`, `app_auditor` ou `app_member` selon le rôle de la session (rapport, section 7.2).

Pour repartir de zéro sur les rôles et comptes (VM du labo uniquement) : `sudo mysql < sql/98_reset_roles.sql`, puis relancer `02`, `03` et `set_app_passwords.sh`.

### 4. Configurer et déployer l'application

1. Copier la configuration (aucun mot de passe dedans : `app/includes/db.php` lit ceux des comptes `app_*` dans `config/db_accounts.env`). `config.php` n'est jamais commité.
   ```bash
   cp app/config/config.example.php app/config/config.php
   ```
2. Générer la clé de chiffrement dans `keys/` (voir P6). Les clés ne sont jamais commitées.
3. Lancer l'application et tester l'authentification (P3) :
   ```bash
   php -S localhost:8000 -t app/public      # 2e terminal ; ouvrir http://localhost:8000
   bash scripts/test_auth.sh                # attendu : 25 PASS, 0 FAIL
   ```
   Seul `app/public/` doit être exposé. Avec Apache (`DocumentRoot` = `app/public`), `www-data` doit pouvoir lire `config/db_accounts.env` (voir `evidence/P03_authentification/README.md`).
4. Créer un compte applicatif : `php scripts/create_user.php <username> <role>` (mot de passe saisi sans écho).

### Travailler à plusieurs

- Tout changement de la base passe par un script du dossier `sql/` : une commande tapée directement dans `mysql>` n'existe que dans votre VM.
- Avant de travailler : `git pull`. Après : `git add` → `git commit` → `git pull` → `git push`.

## Comptes de test

Créés par `01_create_db.sql`. Mot de passe de **tous** les comptes de test : `Library@2026` (labo uniquement).

| Compte | Rôle |
|---|---|
| admin.rachidi | admin |
| y.alaoui, n.tazi, h.berrada | librarian |
| f.idrissi | accountant |
| o.chraibi | auditor |
| s.bennani … (16 adhérents) | member |

Les 20 adhérents n'ont pas tous un compte : 4 sont inscrits au guichet seulement (`members.user_id` NULL), dont Walid Zerouali et Rania Amrani. L'adhésion de Rania Amrani n'est pas active.

Les CIN, téléphones, adresses et numéros de carte sont fictifs (numéros de carte de test publics).

## Règles

- Toute modification du schéma passe par le Membre 1
- Aucun mot de passe, clé ou sauvegarde dans Git
- Chaque preuve dans `evidence/` est accompagnée d'une explication
- Les tests d'attaque se font uniquement dans la VM du labo
