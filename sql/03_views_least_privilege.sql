-- =====================================================================
-- P2 - VUES DE MOINDRE PRIVILÈGE
-- Responsable : Membre 2
-- À exécuter après 02_users_roles.sql (les rôles doivent exister).
--
-- Principe : une vue ne montre que les colonnes dont un rôle a besoin.
-- SQL SECURITY DEFINER : la vue lit la table avec les droits de son
-- créateur (l'administrateur MySQL) ; le rôle n'a besoin que de
-- SELECT sur la vue, jamais sur la table.
-- =====================================================================

USE library_db;

-- ---------------------------------------------------------------------
-- v_admin_users — comptes SANS password_hash (role_admin)
-- ---------------------------------------------------------------------
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_admin_users AS
SELECT user_id, username, role, is_active, failed_attempts,
       locked_until, last_login, created_at
FROM users;

GRANT SELECT ON library_db.v_admin_users TO 'role_admin';

-- ---------------------------------------------------------------------
-- v_librarian_members — membres SANS cin, address, date_of_birth
-- (role_librarian)
-- ---------------------------------------------------------------------
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_librarian_members AS
SELECT member_id, full_name, email, phone, membership_date, membership_status
FROM members;

GRANT SELECT ON library_db.v_librarian_members TO 'role_librarian';

-- ---------------------------------------------------------------------
-- v_staff_directory — collègues : nom et fonction seulement, SANS salaire
-- ni téléphone (role_librarian, role_auditor)
-- ---------------------------------------------------------------------
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_staff_directory AS
SELECT staff_id, full_name, position
FROM staff;

GRANT SELECT ON library_db.v_staff_directory TO 'role_librarian';
GRANT SELECT ON library_db.v_staff_directory TO 'role_auditor';

-- ---------------------------------------------------------------------
-- v_staff_salaries — salaires pour le comptable, sans contacts personnels
-- ---------------------------------------------------------------------
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_staff_salaries AS
SELECT staff_id, full_name, position, salary
FROM staff;

GRANT SELECT ON library_db.v_staff_salaries TO 'role_accountant';

-- ---------------------------------------------------------------------
-- v_accountant_payments — paiements SANS card_number ni card_holder
-- (role_accountant, role_auditor)
-- ---------------------------------------------------------------------
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_accountant_payments AS
SELECT payment_id, fine_id, amount, method, paid_at, received_by
FROM payments;

GRANT SELECT ON library_db.v_accountant_payments TO 'role_accountant';
GRANT SELECT ON library_db.v_accountant_payments TO 'role_auditor';

-- ---------------------------------------------------------------------
-- v_auditor_loans — emprunts en lecture seule (role_auditor)
-- ---------------------------------------------------------------------
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_auditor_loans AS
SELECT loan_id, member_id, copy_id, processed_by, loan_date, due_date, return_date
FROM loans;

GRANT SELECT ON library_db.v_auditor_loans TO 'role_auditor';
