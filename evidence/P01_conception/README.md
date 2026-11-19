# Preuves — Phase 1 : conception de la base

Responsable : Membre 1 (Oula EL-LAABI) · Date : 16/11/2026
Environnement : VM du labo `datasec-lab` (Ubuntu 24.04, MySQL 8.0.46)

## 01_creation_base_vm.png — création de la base dans la VM

**Commandes :**
```bash
git clone https://github.com/oulael-laabi/library-db-security.git
cd library-db-security
mysql --version
sudo mysql < sql/01_create_db.sql
sudo mysql -e "USE library_db; SHOW TABLES;"
```

**Ce que la capture prouve :**
- Le projet est récupéré depuis le dépôt Git privé : la base se **reproduit** à partir des scripts livrés, comme l'exige l'énoncé.
- La version est MySQL **8.0.46**, donc supérieure à 8.0.16 : les contraintes `CHECK` (montant d'amende positif, salaire ≥ 0…) sont réellement appliquées. Avant 8.0.16, MySQL les ignorait silencieusement.
- Le script `01_create_db.sql` s'exécute **sans aucune erreur** : aucun message n'apparaît entre la commande et l'invite suivante.
- Les **9 tables** du schéma sont créées : `books`, `copies`, `fines`, `loans`, `members`, `payments`, `reservations`, `staff`, `users`. Ce sont exactement celles de l'ERD (`docs/erd/library_db.png`).

## 02_comptage_donnees.png — données de test chargées

**Commande :**
```sql
SELECT 'users', COUNT(*) FROM users
UNION ALL SELECT 'members', COUNT(*) FROM members
UNION ALL SELECT 'books',   COUNT(*) FROM books
UNION ALL SELECT 'loans',   COUNT(*) FROM loans
UNION ALL SELECT 'fines',   COUNT(*) FROM fines;
```

**Ce que la capture prouve :**

| Table | Attendu | Obtenu |
|---|---|---|
| users | 22 | 22 |
| members | 20 | 20 |
| books | 30 | 30 |
| loans | 64 | 64 |
| fines | 17 | 17 |

- Toutes les données de test sont insérées. Aucune ligne n'a été rejetée par une contrainte : les clés étrangères, les `UNIQUE` et les `CHECK` sont donc cohérents avec les données.
- Ces données servent de base commune aux autres phases : 22 comptes pour le RBAC (P2) et l'authentification (P3), des données personnelles en clair pour le chiffrement avant/après (P6), des amendes pour l'incident simulé (P10).

*Remarque :* l'en-tête de la première colonne affiche « users », car MySQL reprend le premier libellé de la requête comme nom de colonne. Cela n'affecte pas le résultat.

## 03_tests_integrite.png — installation complète et tentatives frauduleuses bloquées

Date : 18/11/2026, VM du labo, depuis la version `main` du dépôt.

### Partie 1 — installation selon le README

**Commandes :**
```bash
for f in sql/0*.sql; do echo "== $f"; sudo mysql < "$f"; done
sudo mysql -e "USE library_db; SELECT 'users',COUNT(*) FROM users UNION ALL … FROM payments;"
```

**Ce que la capture prouve :**
- La procédure d'installation du `README.md` fonctionne telle quelle : les scripts `01` à `06` s'exécutent dans l'ordre sans aucune erreur. À cette date, `02` à `06` ne contiennent encore que leur en-tête.
- Les 9 tables contiennent exactement les données attendues : 22 users, 6 staff, 20 members, 30 books, 57 copies, 64 loans, 7 reservations, 17 fines, 9 payments.

### Partie 2 — 5 tentatives frauduleuses ou impossibles

Chaque commande est tapée **directement dans MySQL, en root, sans passer par l'application**. Chacune doit être refusée.

| # | Tentative | Pourquoi c'est dangereux | Erreur obtenue | Contrainte qui bloque |
|---|---|---|---|---|
| 1 | Insérer une amende de −5 DH | Une amende négative est un « crédit » caché : de l'argent qui disparaît de la caisse | `ERROR 3819` | `ck_fines_amount` : `CHECK (amount > 0)` |
| 2 | Passer une amende à `waived` sans renseigner `waived_by` | Une amende annulée anonymement : impossible de savoir qui a fait la fraude (scénario de l'incident P10) | `ERROR 3819` | `ck_fines_waived` : `waived` ⇔ `waived_by` renseigné |
| 3 | Prêter un exemplaire déjà en cours d'emprunt | Deux emprunts en même temps sur un même livre physique : l'inventaire devient faux | `ERROR 1062` | `uq_loans_one_active_per_copy` : index `UNIQUE` sur la colonne calculée `active_copy_id` |
| 4 | Créer une deuxième amende « late » pour le même emprunt | Faire payer deux fois le même retard à un adhérent | `ERROR 1062` | `uq_fines_loan_reason` : `UNIQUE (loan_id, reason)` |
| 5 | Supprimer l'adhérent n° 1, qui a des emprunts | Effacer un adhérent ferait disparaître son historique et ses dettes | `ERROR 1451` | `fk_loans_member` : clé étrangère `ON DELETE RESTRICT` |

**Ce que la capture prouve :**
- Les **5 tentatives sont refusées** par MySQL, et aucune donnée n'a été modifiée.
- L'intégrité est garantie **par la base elle-même**, pas seulement par le code PHP. Si l'application est contournée (par exemple par une injection SQL en P4), ou si un utilisateur malveillant accède directement à la base, ces règles restent appliquées.
- Chaque erreur nomme la contrainte responsable (`ck_…`, `uq_…`, `fk_…`) : les noms explicites donnés dans `01_create_db.sql` rendent la preuve lisible.

Ces exigences correspondent aux exigences d'intégrité I1 à I5 de la section 4.5 du rapport, et aux tests décrits en section 3.5.
