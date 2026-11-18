# Least Privilege

> Responsable : Membre 2

# P2 — Comptes de test RBAC

## Objectif

Valider les permissions des rôles MySQL dans la base library_db.

## Comptes utilisés

| Compte | Rôle attribué |
|---|---|
| test_admin@localhost | role_admin |
| test_librarian@localhost | role_librarian |
| test_accountant@localhost | role_accountant |
| test_auditor@localhost | role_auditor |
| test_member@localhost | role_member |

## Procédure de création

Les comptes doivent être créés par un administrateur MySQL.

Exemple pour le compte administrateur :

    CREATE USER IF NOT EXISTS 'test_admin'@'localhost'
    IDENTIFIED BY '<mot_de_passe_local>';

    GRANT 'role_admin' TO 'test_admin'@'localhost';

    SET DEFAULT ROLE 'role_admin'
    TO 'test_admin'@'localhost';

La même procédure doit être adaptée aux quatre autres comptes.

Les rôles doivent être créés préalablement avec
sql/02_users_roles.sql.

Les vues et leurs permissions sont définies dans
sql/03_views_least_privilege.sql.

## Vérifications effectuées

Les cinq comptes ont été vérifiés dans :

- mysql.user
- mysql.role_edges
- mysql.default_roles

Résultats :

- comptes présents ;
- comptes non verrouillés ;
- rôles correctement attribués ;
- rôles par défaut correctement configurés.

## Sécurité

Les mots de passe utilisés pour les tests sont locaux.

Aucun mot de passe réel ne doit être publié sur GitHub.

Les comptes de test ne doivent pas être utilisés
dans un environnement de production.

## Limites

La création des comptes de test n'est pas automatisée
dans les scripts SQL principaux.

Les permissions accordées par les scripts RBAC ne
révoquent pas automatiquement d'anciens privilèges
éventuellement présents sur une installation existante.

## Reinitialisation controlee des roles RBAC

Le script `sql/02_users_roles.sql` utilise `CREATE ROLE IF NOT EXISTS`
pour permettre une execution sans suppression des roles existants.

Pour reinitialiser les privileges, un script distinct est disponible :
`sql/02_reset_roles.sql`.

Ce script contient `DROP ROLE IF EXISTS` pour les six roles RBAC.

ATTENTION : cette operation supprime les roles et leurs attributions.
Elle ne doit pas etre executee sur la base active sans autorisation.

Procedure de reinitialisation controlee :
1. Sauvegarder les attributions de roles de tous les comptes concernes.
2. Executer `sql/02_reset_roles.sql` dans un environnement de test.
3. Reexecuter `sql/02_users_roles.sql`.
4. Reexecuter `sql/03_views_least_privilege.sql`.
5. Restaurer les attributions des comptes non couverts par les scripts.
6. Verifier les permissions avec `SHOW GRANTS` et les tests RBAC.

Cette procedure est documentee mais n'a pas encore ete testee
de bout en bout.
