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
