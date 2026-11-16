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
