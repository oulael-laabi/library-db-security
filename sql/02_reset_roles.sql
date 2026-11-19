-- ============================================
-- P2 - REINITIALISATION CONTROLEE DES ROLES
-- Responsable : Membre 2
-- ============================================

-- ATTENTION :
-- Script destructif pour les roles et leurs privileges.
-- Ne pas executer sur une base active sans autorisation.
-- Les attributions de roles aux comptes seront supprimees.
-- Sauvegarder les attributions avant toute execution.
-- Apres execution, relancer 02_users_roles.sql
-- puis 03_views_least_privilege.sql.
-- Restaurer aussi les attributions des autres comptes.

DROP ROLE IF EXISTS
    'role_admin',
    'role_librarian',
    'role_accountant',
    'role_member',
    'role_auditor',
    'role_app';
