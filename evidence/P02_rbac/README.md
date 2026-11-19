# Preuves — Phase 2 : RBAC et moindre privilège

Responsable : Membre 2 (Mohammed Adam MEZZAT) · Version finale : Membre 1 (Oula EL-LAABI) · Date : 19/11/2026
Environnement : VM du labo `datasec-lab` (Ubuntu 24.04, MySQL 8.0.46-0ubuntu0.24.04.4)

Les trois fichiers sont des sorties texte brutes, produites par les scripts du dépôt. N'importe qui peut les reproduire à l'identique depuis le README principal.

**Commandes qui ont produit ces preuves :**
```bash
sudo mysql < sql/98_reset_roles.sql          # repartir d'un état propre
sudo mysql < sql/02_users_roles.sql
sudo mysql < sql/03_views_least_privilege.sql
bash scripts/set_app_passwords.sh
E=evidence/P02_rbac
bash scripts/test_privileges.sh   | tee $E/p2_privilege_tests.txt
bash scripts/demo_grant_revoke.sh | tee $E/p2_grant_revoke_demo.txt
sudo mysql -t < sql/99_privilege_tests.sql > $E/p2_grants_overview.txt
```

## p2_privilege_tests.txt — 39 tests « autorisé / refusé »

Le script se connecte successivement avec chacun des 6 comptes de l'application et exécute des requêtes :
- **ALLOW** : une requête que le rôle doit pouvoir faire pour son travail. Elle doit réussir.
- **DENY** : une requête hors de son rôle. MySQL doit la refuser avec `ERROR 1142`, droit manquant sur une table, ou `ERROR 1143`, droit manquant sur une colonne.

Les écritures autorisées sont faites dans une transaction annulée (`ROLLBACK`) : les données de test ne changent pas.

**Résultat : 39 PASS, 0 FAIL** (16 ALLOW, 23 DENY).

| Compte | Exemple autorisé | Exemple refusé | Erreur obtenue |
|---|---|---|---|
| `app_auth` | lire `password_hash` pour `password_verify()` | lire le catalogue | `1142 … table 'books'` |
| `app_admin` | désactiver le compte n° 22 | lire `password_hash` | `1143 … column 'password_hash'` |
| `app_librarian` | enregistrer un retour | lire la CIN des membres | `1143 … column 'cin'` |
| `app_accountant` | lire les salaires via `v_staff_salaries` | baisser le montant d'une amende | `1143 … column 'amount'` |
| `app_auditor` | lire les emprunts via `v_auditor_loans` | modifier une amende | `1142 … table 'fines'` |
| `app_member` | voir ses emprunts | prolonger son emprunt | `1142 … table 'loans'` |

**Ce que la preuve démontre :**
- Chaque rôle peut faire **son travail**. Les 16 ALLOW réussissent, y compris la désactivation d'un compte par l'admin, qui échouait dans la première version de la P2 faute de `SELECT (user_id)`.
- Chaque rôle est **bloqué par MySQL lui-même** dès qu'il sort de son périmètre, et pas seulement par le code PHP. C'est l'intérêt d'un compte MySQL par rôle : une injection SQL sur une page membre (P4) s'exécuterait avec les droits de `app_member`, et les 5 DENY de ce compte resteraient refusés.
- Le refus peut porter sur **une seule colonne** (`ERROR 1143`). Le bibliothécaire travaille sur la table `members`, mais la colonne `cin` lui reste interdite : c'est la classification « Confidential » de la section 4 appliquée colonne par colonne.
- Aucun `DELETE` ne passe, quel que soit le compte : l'historique (emprunts, amendes, paiements) ne peut pas être effacé (exigences d'intégrité, section 4.5).

## p2_grant_revoke_demo.txt — GRANT puis REVOKE, vus depuis le compte

**Scénario :** `app_member` n'a aucun droit sur la table `staff`, qui contient les salaires et les téléphones du personnel.

| Étape | Action de l'administrateur | `SELECT … FROM staff` en `app_member` |
|---|---|---|
| 1. Avant | `SHOW GRANTS` : aucun droit sur `staff` | `ERROR 1142` |
| 2. GRANT | `GRANT SELECT ON library_db.staff TO 'role_member'` | 2 lignes : Karim Rachidi, Youssef Alaoui |
| 3. REVOKE | `REVOKE SELECT ON library_db.staff FROM 'role_member'` | `ERROR 1142` |

**Ce que la preuve démontre :**
- `GRANT` et `REVOKE` agissent **immédiatement** sur le compte, sans redémarrage.
- Le droit est donné au **rôle**, pas au compte. Tous les comptes qui ont `role_member` le gagnent et le perdent en même temps. C'est l'avantage du RBAC : changer ce qu'un métier peut faire, c'est une seule instruction, pas une par utilisateur.
- Le script se termine toujours par le `REVOKE`, même en cas d'erreur : la démonstration ne peut pas laisser un privilège excessif derrière elle.

## p2_grants_overview.txt — ce qui est accordé (vue de l'administrateur)

Sortie de `sql/99_privilege_tests.sql`, exécuté en administrateur :

| Contrôle | Résultat | Ce qu'il prouve |
|---|---|---|
| `SHOW GRANTS` des 6 rôles | Seulement des droits sur `library_db`, souvent limités à des colonnes ; `USAGE ON *.*` signifie « aucun droit global » | La matrice de la section 7.3 est appliquée telle quelle |
| Rôle attribué et rôle par défaut | Chaque compte `app_*` a exactement un rôle, actif dès la connexion | Pas de compte avec plusieurs métiers |
| Comptes `app_*` | Tous en `localhost`, plugin `caching_sha2_password`, non verrouillés | Aucun accès depuis une autre machine ; hachage moderne du mot de passe MySQL |
| Privilèges globaux des comptes `app_*` | 0 ligne | Aucun compte de l'application n'a de droit sur tout le serveur |
| `DELETE` sur `library_db` | 0 ligne | Personne ne peut supprimer de données |
| Qui peut **lire** `password_hash` ? | `role_app_auth` seul | Même l'administrateur ne peut pas lire un hash (exigence C1, section 4) |
| Vues de moindre privilège | 6 vues, `SQL SECURITY DEFINER`, propriétaire `root@localhost` | Les rôles lisent les colonnes sensibles uniquement à travers ces vues |

*Remarque :* un tableau vide n'apparaît pas dans la sortie de `mysql -t`. L'absence des tableaux « privilèges globaux » et « DELETE » dans le fichier signifie donc **0 ligne**, ce qui est le résultat attendu.

Ces preuves correspondent aux sections 7 (matrice d'accès) et 8 (moindre privilège) du rapport.
