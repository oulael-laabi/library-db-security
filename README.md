# Library Management System — Database Security Project

Projet de groupe, cours Data Security (IA-4A, S7).
Système de gestion de bibliothèque sécurisé : PHP + MySQL 8, sur la VM du labo (Ubuntu 24.04, MySQL lié à 127.0.0.1:3306).

## Équipe

| Membre | Rôle | Phases |
|---|---|---|
| Membre 1 — Oula EL-LAABI | Architecte BD + intégration (coordination) | P1, évaluation finale, rapport |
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

## Installation (à compléter)

1. Exécuter les scripts SQL dans l'ordre : `01_create_db.sql` → `06_detection_queries.sql`
2. Copier `app/config/config.example.php` en `app/config/config.php` et renseigner les identifiants du compte applicatif
3. Générer la clé de chiffrement dans `keys/` (voir section P6)
4. Déployer `app/` sous Apache/PHP

## Comptes de test

Créés par `01_create_db.sql`. Mot de passe de **tous** les comptes de test : `Library@2026` (labo uniquement).

| Compte | Rôle |
|---|---|
| admin.rachidi | admin |
| y.alaoui, n.tazi, h.berrada | librarian |
| f.idrissi | accountant |
| o.chraibi | auditor |
| s.bennani … (16 adhérents) | member (w.zerouali est désactivé) |

Les CIN, téléphones, adresses et numéros de carte sont fictifs (numéros de carte de test publics).

## Règles

- Toute modification du schéma passe par le Membre 1
- Aucun mot de passe, clé ou sauvegarde dans Git
- Chaque preuve dans `evidence/` est accompagnée d'une explication
- Les tests d'attaque se font uniquement dans la VM du labo
