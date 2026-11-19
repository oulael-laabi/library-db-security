-- ============================================
-- P2 - LEAST PRIVILEGE VIEWS
-- Responsable : Membre 2
-- ============================================

USE library_db;

-- Librarian view: limited member information

CREATE OR REPLACE
SQL SECURITY DEFINER
VIEW v_librarian_members AS
SELECT
    member_id,
    full_name,
    email,
    phone,
    membership_status
FROM members;
-- P2 – Vues pour le moindre privilège (v_member_self, v_members_public…)
-- Autoriser le bibliothecaire a consulter la vue
GRANT SELECT
ON library_db.v_librarian_members
TO 'role_librarian';
-- Vue securisee des paiements pour le comptable

CREATE OR REPLACE
SQL SECURITY DEFINER
VIEW v_accountant_payments AS
SELECT
    payment_id,
    fine_id,
    amount,
    method,
    paid_at,
    received_by
FROM payments;

-- Autoriser le comptable a consulter cette vue

GRANT SELECT
ON library_db.v_accountant_payments
TO 'role_accountant';
-- Vue des emprunts pour l'auditeur
CREATE OR REPLACE
SQL SECURITY DEFINER
VIEW v_auditor_loans AS
SELECT
    loan_id,
    member_id,
    copy_id,
    processed_by,
    loan_date,
    due_date,
    return_date
FROM loans;

-- Autorisation de lecture seule
GRANT SELECT
ON library_db.v_auditor_loans
TO 'role_auditor';
-- Vue securisee des utilisateurs pour l'administrateur

CREATE OR REPLACE
SQL SECURITY DEFINER
VIEW library_db.v_admin_users AS
SELECT
    user_id,
    username,
    role,
    is_active,
    failed_attempts,
    locked_until,
    last_login,
    created_at
FROM library_db.users;

GRANT SELECT
ON library_db.v_admin_users
TO 'role_admin';

