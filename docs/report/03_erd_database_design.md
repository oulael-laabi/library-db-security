# 3. ER Diagram and Database Design

> Responsible: Member 1 (Oula EL-LAABI)
> Script: `sql/01_create_db.sql` · ERD source: `docs/erd/library_db.dbml` · ERD image: `docs/erd/library_db.png`

## 3.1 Overview

The `library_db` database supports the daily operations of a public library: managing the catalogue and its physical copies, registering members, recording loans and returns, handling reservations, and issuing and collecting fines. It contains **9 related tables**, linked by **12 foreign keys**, and runs on **MySQL 8.0** (InnoDB engine, `utf8mb4` character set) on the course lab VM.

![Figure 1 – Entity Relationship Diagram of the library_db database](../erd/library_db.png)

*Figure 1 – Entity Relationship Diagram of the library_db database*

The tables form three groups:

| Group | Tables | Content |
|---|---|---|
| Accounts and people | `users`, `staff`, `members` | Who can log in, the library's employees and its members |
| Catalogue | `books`, `copies` | The works (titles) and the physical copies on the shelves |
| Operations | `loans`, `reservations`, `fines`, `payments` | What happens every day at the desk |

## 3.2 Design principles

Each principle below is a design decision with a security purpose, not only a modelling choice.

| # | Decision | Reason |
|---|---|---|
| D1 | **Login accounts (`users`) are separate from profiles (`staff`, `members`).** | A role that needs to read a member's profile never touches the table holding password hashes. This makes least privilege possible at table level (P2). |
| D2 | **A book (`books`) is separate from its physical copies (`copies`).** | A library owns several copies of the same title. A loan concerns one specific copy (barcode), so a lost or damaged copy can be traced exactly. |
| D3 | **Accounts are deactivated, never deleted** (`users.is_active`). | Deleting an account would erase the link between past actions and their author. Deactivation keeps the audit trail intact (P7, P10). |
| D4 | **Every foreign key uses `ON DELETE RESTRICT`.** | Deleting a member who still has loans, or a staff member who processed payments, is refused. No history disappears through a cascade. |
| D5 | **Every financial action is attributed to a staff member** (`loans.processed_by`, `fines.waived_by`, `payments.received_by`). | Each sensitive operation answers the question "who did it?", which is the basis of the incident investigation (P10). |
| D6 | **Business rules are enforced by the database itself** (`CHECK`, `UNIQUE`, generated column). | Even if the application is bypassed (for example through SQL injection, P4), the database still refuses impossible or fraudulent data. |
| D7 | **Strict SQL mode and `ENUM` columns.** | Invalid values (an unknown role, a negative amount) are rejected instead of being silently converted. |
| D8 | **Sensitive columns are stored in plaintext in this first script, on purpose.** | This is the documented "before" state. Member 5 encrypts them in `04_encryption.sql` (P6) to provide before/after evidence. |

## 3.3 Relationships

| Relationship | Cardinality | Meaning |
|---|---|---|
| `staff.user_id` → `users.user_id` | 1 – 0..1 | An employee has at most one login account (`UNIQUE`). |
| `members.user_id` → `users.user_id` | 1 – 0..1 | A member may have an online account; `NULL` means registered at the desk only. |
| `copies.book_id` → `books.book_id` | 1 – N | A book has several physical copies. |
| `loans.member_id` → `members.member_id` | 1 – N | A member makes many loans over time. |
| `loans.copy_id` → `copies.copy_id` | 1 – N | A copy is lent many times, but only once at a time (see `active_copy_id`). |
| `loans.processed_by` → `staff.staff_id` | 1 – N | The librarian who recorded the loan. |
| `reservations.member_id` → `members.member_id` | 1 – N | A member can reserve several books. |
| `reservations.book_id` → `books.book_id` | 1 – N | A reservation is made on a title, not on a specific copy. |
| `fines.loan_id` → `loans.loan_id` | 1 – N | A loan can produce fines (lateness, loss, damage), at most one per reason. |
| `fines.waived_by` → `staff.staff_id` | 1 – N | The staff member who cancelled a fine (mandatory when status is `waived`). |
| `payments.fine_id` → `fines.fine_id` | 1 – N | A fine is settled by one or more payments. |
| `payments.received_by` → `staff.staff_id` | 1 – N | The staff member who received the payment. |

## 3.4 Description of the major tables

The security classification of each table and column is given in Section 4; this section describes what each table stores and how its integrity is protected.

### `users` — login accounts

Stores the credentials used to log in to the application, for both staff and members.

| Key columns | Description |
|---|---|
| `username` | Unique login name (`UNIQUE`). |
| `password_hash` | Bcrypt hash (`$2y$12$…`, cost 12), compatible with PHP `password_verify()`. A `CHECK` requires at least 60 characters, so a short plaintext password cannot be stored by mistake. |
| `role` | `ENUM('admin','librarian','accountant','auditor','member')`: the application role, used for redirection after login (P3) and mapped to database roles (P2). |
| `is_active`, `failed_attempts`, `locked_until` | Account deactivation and temporary lockout after repeated failed logins (P3). |
| `last_login`, `created_at` | Account activity, useful for auditing. |

*Test data:* 22 accounts — 1 administrator, 3 librarians, 1 accountant, 1 auditor and 16 members.

### `staff` — library employees

| Key columns | Description |
|---|---|
| `user_id` | Link to the login account (`UNIQUE`: one account per person). |
| `full_name`, `email`, `phone` | Contact details (`email` is `UNIQUE`). |
| `position` | `ENUM('Administrateur','Bibliothécaire','Comptable','Auditeur')`. |
| `salary` | Monthly salary, `CHECK (salary >= 0)`. |
| `hire_date` | Date of hiring. |

*Test data:* 6 employees, salaries from 6,200 to 12,000 DH.

### `members` — library members

| Key columns | Description |
|---|---|
| `user_id` | Optional link to an online account; `NULL` for the 4 members registered at the desk only. |
| `cin` | National identity card number, `UNIQUE` (one membership per person). |
| `full_name`, `email`, `phone`, `address`, `date_of_birth` | Identity and contact data (`email` is `UNIQUE`). |
| `membership_date`, `membership_status` | `ENUM('active','suspended','expired')`: a suspended member cannot borrow. |

*Test data:* 20 members, 19 active and 1 with an inactive membership.

### `books` — the catalogue

| Key columns | Description |
|---|---|
| `isbn` | International book number, `UNIQUE`. |
| `title`, `author`, `publisher`, `category` | Catalogue information; `title` and `author` are indexed for search. |
| `publication_year` | `CHECK (publication_year BETWEEN 1000 AND 2100)`. |

*Test data:* 30 titles. The book-search page built on this table is the controlled SQL-injection target of P4/P5, because it is the most exposed entry point of the application.

### `copies` — physical copies

| Key columns | Description |
|---|---|
| `book_id` | The title this copy belongs to. |
| `barcode` | Label stuck on the copy, `UNIQUE`. |
| `status` | `ENUM('available','on_loan','lost','withdrawn')`. |
| `location`, `acquisition_date` | Shelf location and date of acquisition. |

*Test data:* 57 copies — 43 available, 12 on loan, 1 lost and 1 withdrawn.

### `loans` — loans and returns

| Key columns | Description |
|---|---|
| `member_id`, `copy_id`, `processed_by` | Who borrowed, which copy, and which librarian recorded it. |
| `loan_date`, `due_date`, `return_date` | `CHECK (due_date > loan_date)` and `CHECK (return_date IS NULL OR return_date >= loan_date)`; `return_date` is `NULL` while the book is still out. |
| `active_copy_id` | **Generated column**: equals `copy_id` while the loan is open and `NULL` once the book is returned. Its `UNIQUE` index guarantees that **the same copy can never be lent twice at the same time**, a rule MySQL cannot express with a simple `CHECK`. |

*Test data:* 64 loans, 13 of them still open.

### `reservations` — waiting list

A member reserves a title when all its copies are on loan.

| Key columns | Description |
|---|---|
| `member_id`, `book_id` | Who reserved which title. |
| `reserved_at` | Timestamp (defaults to the current time). |
| `status` | `ENUM('pending','fulfilled','cancelled','expired')`. |

*Test data:* 7 reservations.

### `fines` — penalties

Late returns cost 2 DH per day; a lost copy costs 150 DH.

| Key columns | Description |
|---|---|
| `loan_id` | The loan that caused the fine. |
| `amount` | `CHECK (amount > 0)`: a negative fine would be a hidden credit. |
| `reason` | `ENUM('late','lost','damaged')`; `UNIQUE (loan_id, reason)` prevents charging the same fine twice. |
| `status` | `ENUM('unpaid','paid','waived')`. |
| `waived_by` | Staff member who cancelled the fine. `CHECK ((status = 'waived') = (waived_by IS NOT NULL))`: **a fine can never be waived anonymously**. This column is central to the simulated incident (P10). |

*Test data:* 17 fines — 7 unpaid (186 DH), 9 paid (86 DH) and 1 waived (10 DH).

### `payments` — settlement of fines

| Key columns | Description |
|---|---|
| `fine_id` | The fine being paid. |
| `amount` | `CHECK (amount > 0)`. |
| `method` | `ENUM('cash','card')`. |
| `card_number`, `card_holder` | Card details; `CHECK ((method = 'card') = (card_number IS NOT NULL))` ensures a card payment always has a card number and a cash payment never does. |
| `paid_at`, `received_by` | When the payment was made and which staff member received it. |

*Test data:* 9 payments — 4 in cash (44 DH) and 5 by card (42 DH). Their total (86 DH) matches the 9 paid fines exactly. The card numbers are public test numbers, not real cards.

## 3.5 Integrity tests

Eight deliberately fraudulent or impossible operations were attempted against the database and all were rejected by the constraints, independently of any application code. Examples:

| Attempt | Rejected by |
|---|---|
| Insert a fine with a negative amount | `CHECK (amount > 0)` |
| Waive a fine without recording who did it | `CHECK` on `status` / `waived_by` |
| Lend a copy that is already on loan | `UNIQUE (active_copy_id)` |
| Charge the same late fine twice for one loan | `UNIQUE (loan_id, reason)` |
| Delete a member who still has loans | `ON DELETE RESTRICT` |

## 3.6 Reproducibility

The whole database, including its test data, is created by a single script and can be rebuilt at any time:

```bash
git clone https://github.com/oulael-laabi/library-db-security.git
cd library-db-security
sudo mysql < sql/01_create_db.sql
```

The script drops and recreates `library_db`, so running it again always returns to a clean, known state. It was executed on the lab VM (Ubuntu 24.04, MySQL 8.0.46) without errors; the evidence is in `evidence/P01_conception/`. MySQL 8.0.16 or later is required, because earlier versions parse `CHECK` constraints but do not enforce them.

All accounts in the test data use the lab-only password `Library@2026`. Identity numbers, phone numbers and addresses are fictitious.
