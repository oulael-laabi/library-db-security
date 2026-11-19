# 8. Least-Privilege Implementation

> Responsible: Member 2 (Mohammed Adam MEZZAT)
> Scripts: `sql/02_users_roles.sql`, `sql/03_views_least_privilege.sql`, `scripts/set_app_passwords.sh` · Evidence: `evidence/P02_rbac/`

Section 7 defines who may do what. This section explains how the principle of least privilege is applied in practice: each account receives only the tables, columns and operations its job needs, and nothing by default.

## 8.1 Three levels of restriction

MySQL lets us restrict access at three levels. We use the narrowest level that still lets the role work.

| Level | Example in our system | When we use it |
|---|---|---|
| Table | `GRANT SELECT, INSERT, UPDATE ON books TO role_librarian` | The role needs the whole table (catalogue) |
| Column | `GRANT UPDATE (status, waived_by) ON fines TO role_accountant` | The role needs only some columns: the accountant can waive a fine but cannot change its amount |
| View | `GRANT SELECT ON v_librarian_members TO role_librarian` | The role must read a table that contains confidential columns |

Column grants control both directions. The librarian can **insert** a member, including the CIN typed at the desk during registration, but can never **read** the CIN afterwards, because no `SELECT` is granted on that column.

## 8.2 Least-privilege views

All views use `SQL SECURITY DEFINER`: the view reads the table with the rights of its creator (the MySQL administrator), so the role only needs `SELECT` on the view, never on the table.

| View | Granted to | Shows | Hides (classification, section 4) |
|---|---|---|---|
| `v_admin_users` | admin | user_id, username, role, is_active, failed_attempts, locked_until, last_login, created_at | `password_hash` (Critical) |
| `v_librarian_members` | librarian | member_id, full_name, email, phone, membership_date, membership_status | `cin`, `address`, `date_of_birth` (Confidential) |
| `v_staff_directory` | librarian, auditor | staff_id, full_name, position | `salary`, `phone`, `email` |
| `v_staff_salaries` | accountant | staff_id, full_name, position, salary | personal contact details |
| `v_accountant_payments` | accountant, auditor | payment_id, fine_id, amount, method, paid_at, received_by | `card_number`, `card_holder` (Financial) |
| `v_auditor_loans` | auditor | every loan column | — (read-only access, no write grant) |

## 8.3 Application accounts

| Account | Default role | Used by |
|---|---|---|
| `app_auth` | `role_app_auth` | Login page only |
| `app_admin` | `role_admin` | Pages of a logged-in administrator |
| `app_librarian` | `role_librarian` | Pages of a logged-in librarian |
| `app_accountant` | `role_accountant` | Pages of a logged-in accountant |
| `app_auditor` | `role_auditor` | Pages of a logged-in auditor |
| `app_member` | `role_member` | Pages of a logged-in member |

Hardening choices for these accounts:

- **`'localhost'` only**: the accounts cannot connect from another machine.
- **No global privilege** and no privilege on other databases (`sql/99_privilege_tests.sql`, check 4).
- **No password in Git.** Accounts are created with `RANDOM PASSWORD`. `scripts/set_app_passwords.sh` then generates a 24-character password per account, applies it with `ALTER USER`, and writes it to `config/db_accounts.env` (mode 600, listed in `.gitignore`). The PHP configuration and the test script read this file. Running the script again rotates every password.
- **Default role set** (`SET DEFAULT ROLE`), so the right privileges are active from the first query, and only those.

## 8.4 What least privilege prevents: examples

| Attempt | Account | MySQL answer |
|---|---|---|
| Read the national ID numbers | `app_librarian` | `ERROR 1143: SELECT command denied … for column 'cin'` |
| Lower a fine to 1 MAD | `app_accountant` | `ERROR 1143: UPDATE command denied … for column 'amount'` |
| Extend one's own loan | `app_member` | `ERROR 1142: UPDATE command denied … for table 'loans'` |
| Delete a payment | `app_accountant` | `ERROR 1142: DELETE command denied … for table 'payments'` |
| Read password hashes | `app_admin` | `ERROR 1143: SELECT command denied … for column 'password_hash'` |
| Read the catalogue during login | `app_auth` | `ERROR 1142: SELECT command denied … for table 'books'` |

Full results: `evidence/P02_rbac/p2_privilege_tests.txt` (39 tests, all passed).

## 8.5 Reset procedure

`sql/02_users_roles.sql` uses `CREATE ROLE IF NOT EXISTS` and `CREATE USER IF NOT EXISTS`, so it can be run again safely. It only **adds** privileges: it never removes one granted earlier by hand. To return to a known state, `sql/98_reset_roles.sql` drops the six application accounts and the six roles, including the objects of the first version of phase 2 (`role_app`, `app_library`, `test_*` accounts). It is used only in the lab VM, followed by `02`, `03` and `set_app_passwords.sh`. This cycle was tested end to end: after the reset no `app_*` account remains, and after reinstalling, the 39 tests pass again.
