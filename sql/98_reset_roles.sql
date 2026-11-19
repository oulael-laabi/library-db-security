-- =====================================================================
-- P2 - RÉINITIALISATION DES RÔLES ET DES COMPTES DE L'APPLICATION
-- Responsable : Membre 2
--
-- ATTENTION : script destructif. Il supprime les rôles RBAC, leurs
-- privilèges et les comptes de l'application. À utiliser seulement dans
-- la VM du labo, pour repartir d'un état propre.
-- Usage : sudo mysql < sql/98_reset_roles.sql
-- (numéroté 98 pour ne pas être lancé par la boucle « sql/0*.sql » du README)
-- Ensuite : 02_users_roles.sql, 03_views_least_privilege.sql,
-- puis scripts/set_app_passwords.sh.
--
-- Il supprime aussi les objets de la première version de la P2
-- (role_app, app_library, test_*) : sans cela, d'anciens privilèges
-- resteraient actifs sur une installation existante.
-- =====================================================================

-- Comptes (supprimer un compte supprime aussi ses attributions de rôles)
DROP USER IF EXISTS
    'app_auth'@'localhost',
    'app_admin'@'localhost',
    'app_librarian'@'localhost',
    'app_accountant'@'localhost',
    'app_auditor'@'localhost',
    'app_member'@'localhost',
    -- première version
    'app_library'@'localhost',
    'test_admin'@'localhost',
    'test_librarian'@'localhost',
    'test_accountant'@'localhost',
    'test_auditor'@'localhost',
    'test_member'@'localhost';

DROP ROLE IF EXISTS
    'role_admin',
    'role_librarian',
    'role_accountant',
    'role_auditor',
    'role_member',
    'role_app_auth',
    -- première version
    'role_app',
    'role_grant_test';
