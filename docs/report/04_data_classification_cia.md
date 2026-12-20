# 4. Data Classification and CIA Analysis

> Responsible: Member 1 (Oula EL-LAABI), with Member 2 (access-control implications)
> Source of truth: `sql/01_create_db.sql` · ERD: `docs/erd/library_db.png`

This section identifies what the `library_db` database must protect, who owns each piece of information, who may use it, and which confidentiality, integrity and availability requirements follow. It is the input for the access-control matrix (Section 7, P2), the encryption choices (Section 11, P6), the audit scope (Section 12, P7) and the backup strategy (Section 13, P8).

## 4.1 Classification scheme

Five levels are used. Each level comes with a minimum handling rule that the later phases must implement.

| Level | Definition | Impact if disclosed or altered | Minimum handling rule |
|---|---|---|---|
| **Critical** | Data that grants access to the system | Full compromise: an attacker can act as any user | Never stored or shown in clear; no role can read it except the authentication process |
| **Confidential** | Personal data about identifiable people (Moroccan Law 09-08 on personal data) | Privacy breach, identity theft, legal liability (CNDP) | Need-to-know access through views; the most sensitive columns are encrypted at rest |
| **Financial** | Money owed or paid, and payment-card data | Fraud, revenue loss, payment-card data leak | Restricted to finance roles; every change is attributed and audited; card data encrypted |
| **Internal** | Operational data with no personal information | Operational disruption, minor | Staff only; members may only see derived information (e.g. "available") |
| **Public** | Information intended for everyone | None | Readable by any role, including anonymous catalogue search; writable by staff only |

## 4.2 Critical database assets

| Asset | Why it is critical |
|---|---|
| `users.password_hash` (22 accounts) | Gives access to every role, including the administrator. A leak enables offline cracking. |
| Member identity data in `members` (20 members) | National ID (`cin`), address, phone and date of birth: the main privacy and legal exposure. |
| Payment-card data in `payments` (5 card payments) | Card numbers and cardholder names: fraud risk; full card numbers should not normally be retained. |
| Fine records in `fines` (17 fines, 186.00 DH currently unpaid) | The library's receivables. Deleting or waiving a fine is a direct financial fraud (the scenario of the P10 incident). |
| Lending history in `loans` and `reservations` (64 loans, 7 reservations) | Reveals what each person reads: sensitive behavioural data. |
| Staff salaries in `staff` (6 staff, 6,200–12,000 DH) | Confidential HR data. |
| The database service, its backups and its keys | Without them no lending can be recorded; a stolen backup or key exposes everything above. |

## 4.3 Data owners and authorized users

The *data owner* is the business role accountable for the data and for deciding who may access it. The *custodian* (the database administrator) applies the owner's decisions technically but is not the owner.

| Table | Data owner | Authorized users (business need) |
|---|---|---|
| `users` | Administrator | Authentication process (verify the password); administrator (activate or deactivate accounts, unlock them). No role reads `password_hash`. |
| `staff` | Administrator (HR) | Administrator; accountant (salaries only). Librarians see colleagues' names only. |
| `members` | Head librarian | Librarians (register members, update contact details); each member (their own record only, through the application). |
| `books` | Head librarian | Everyone can read; librarians maintain the catalogue. |
| `copies` | Head librarian | Librarians (stock and status); members see availability only. |
| `loans` | Head librarian | Librarians (record loans and returns); the member concerned (own history); auditor (read-only). |
| `reservations` | Head librarian | Librarians; the member concerned (own reservations). |
| `fines` | Accountant | Accountant (issue, collect, waive with attribution); librarians (see whether a member owes money); the member concerned; auditor (read-only). |
| `payments` | Accountant | Accountant and the librarian who receives the payment (insert); auditor (read-only, without card data). |

The role names match those used in `sql/02_users_roles.sql`: `role_admin`, `role_librarian`, `role_accountant`, `role_auditor`, `role_member`, plus `role_app_auth` for the login step. The application uses one MySQL account per role (section 7.2).

## 4.4 Data classification table

Columns not listed (primary keys, foreign keys, dates and statuses) take the classification of their table.

| Table | Column(s) | Level | Justification | Planned control (phase) |
|---|---|---|---|---|
| `users` | `password_hash` | **Critical** | Credential: whoever cracks it logs in as that user. | Bcrypt cost 12 (`$2y$12$…`), `CHECK` length ≥ 60 so no short plaintext password is accepted (P3); no `SELECT` for any role (P2) |
| `users` | `username`, `role`, `is_active`, `failed_attempts`, `locked_until`, `last_login` | Confidential | Reveals who has which privileges and who is locked out: useful for targeting an attack. | Visible to the administrator only, through `v_admin_users` (P2); changes audited (P7) |
| `staff` | `salary` | Confidential | HR data: disclosure harms staff and trust. | Encrypted at rest (P6); accountant and administrator only (P2) |
| `staff` | `phone`, `email`, `full_name` | Confidential | Personal contact data of employees. | `phone` encrypted (P6); names visible to colleagues |
| `members` | `cin` | **Confidential (highest)** | National ID number: enables identity theft; strictly protected under Law 09-08. | Encrypted at rest; a separate hash column keeps the `UNIQUE` check working with random-IV AES (P6); hidden from `v_librarian_members` (P2) |
| `members` | `address`, `date_of_birth`, `phone` | Confidential | Locate and identify a person. | Encrypted at rest (P6); hidden from routine views (P2) |
| `members` | `full_name`, `email`, `membership_status` | Confidential | Personal data needed day to day by the desk. | Need-to-know through views (P2) |
| `loans` | whole table | Confidential | Reading history reveals opinions, health, religion and other private interests. | Members see their own loans only; auditor read-only (P2); access logged (P7) |
| `reservations` | whole table | Confidential | Reading interests, same reasoning as `loans`. | Same as `loans` |
| `fines` | `amount`, `status`, `waived_by` | **Financial** | Receivables; waiving or deleting a fine is fraud. `waived_by` is mandatory so that every waiver is attributed. | `CHECK amount > 0`, `CHECK` waived ⇔ `waived_by` set, `UNIQUE (loan_id, reason)` (P1); no `DELETE` for any role (P2); every change audited (P7) |
| `payments` | `card_number`, `card_holder` | **Financial (highest)** | Payment-card data: direct fraud risk. | Encrypted at rest (P6); hidden from `v_accountant_payments` (P2); see recommendation 4.7 |
| `payments` | `amount`, `method`, `paid_at`, `received_by` | Financial | Proof of payment and of who received the money. | `CHECK amount > 0`, `CHECK` card ⇔ card number (P1); insert-only for finance roles; audited (P7) |
| `copies` | whole table | Internal | Stock and shelf location: no personal data. | Staff write access; members see availability only |
| `books` | whole table | Public | The catalogue is meant to be searched by anyone. | Read for all roles; write for librarians. Its search page is the controlled SQL-injection target (P4/P5), because it is the most exposed entry point |

**In the current state of the database these sensitive columns are deliberately stored in plaintext** (`01_create_db.sql`). This is the documented "before" state. Member 5 encrypts them in `04_encryption.sql` (P6), which provides the before/after evidence.

## 4.5 CIA security analysis

### Confidentiality requirements

| Requirement | How it is met |
|---|---|
| C1. No one can read a password, even an administrator. | Bcrypt hashing; no role is granted `SELECT` on `password_hash`; profile tables (`staff`, `members`) are separate from `users`, so reading a profile never exposes a hash. |
| C2. Personal identifiers (`cin`, address, date of birth, phone, salary, card number, cardholder name) are unreadable if the database files or a backup are stolen. | Encryption at rest (P6); keys stored outside the database and outside Git (`keys/` is git-ignored). |
| C3. Each role sees only the columns it needs. | Least-privilege views (`v_librarian_members`, `v_accountant_payments`, `v_admin_users`…) (P2). |
| C4. A member sees only their own data. | The application filters on the session's `member_id`; the `app_member` account cannot read `members`, `staff`, `users` or `payments` at all, and cannot write to `loans` (P2/P3). |
| C5. Data is protected in transit. | MySQL listens on 127.0.0.1 only; TLS is available and can be required (P6/P9). |

### Integrity requirements

| Requirement | How it is met (already enforced in `01_create_db.sql`) |
|---|---|
| I1. No fraudulent amounts. | `CHECK (amount > 0)` on `fines` and `payments`: a negative fine would be a hidden credit. |
| I2. Every waived fine is attributed to a staff member. | `CHECK ((status = 'waived') = (waived_by IS NOT NULL))`: a waiver without an author is rejected. |
| I3. A copy cannot be lent twice at the same time. | Generated column `active_copy_id` with a `UNIQUE` index. |
| I4. No duplicate fine for the same loan and reason. | `UNIQUE (loan_id, reason)`. |
| I5. No orphan or dangling records. | All foreign keys use `ON DELETE RESTRICT`: deleting a member who still has loans fails. |
| I6. Dates are coherent. | `CHECK (due_date > loan_date)`, `CHECK (return_date >= loan_date)`. |
| I7. A card payment always carries a card number, and a cash payment never does. | `CHECK ((method = 'card') = (card_number IS NOT NULL))`. |
| I8. Invalid values are refused, not silently corrected. | MySQL strict SQL mode (kept in the hardened configuration, P9) together with `ENUM` columns. |
| I9. Every modification can be traced. | Audit trail of `INSERT`/`UPDATE`/`DELETE` on sensitive tables (P7). |

These constraints were tested: 8 deliberately fraudulent inserts were rejected by the database itself, independently of the application.

### Availability requirements

| Requirement | How it is met |
|---|---|
| A1. Lending must keep working during opening hours. | A single MySQL 8 instance on the lab VM; a planned restore procedure (P8). |
| A2. Limited data loss after an incident. | Regular `mysqldump` backups; target recovery point of one day at most (P8). |
| A3. Fast restoration. | Tested `restore.sh` and `verify_restore.sh` scripts (row counts and checksums); target recovery time under one hour (P8). |
| A4. Accounts cannot be destroyed by mistake. | Accounts are deactivated (`is_active = FALSE`) rather than deleted, and `ON DELETE RESTRICT` blocks cascading deletions. |
| A5. Brute-force attempts must not lock everyone out permanently. | Temporary lockout (`failed_attempts`, `locked_until`) instead of permanent blocking (P3). |

### CIA impact rating per table

H = high, M = medium, L = low: the impact on the library if that property is lost.

| Table | C | I | A | Main concern |
|---|---|---|---|---|
| `users` | H | H | H | Account takeover; nobody can log in if it is lost |
| `members` | H | M | M | Identity data (`cin`) |
| `staff` | H | M | L | Salaries |
| `loans` | H | H | H | Privacy and the core lending process |
| `reservations` | M | M | L | Reading interests |
| `fines` | M | **H** | M | Fraud by deletion or unattributed waiver |
| `payments` | **H** | **H** | M | Card data and proof of payment |
| `copies` | L | M | M | Stock accuracy |
| `books` | L | M | M | Catalogue defacement |

## 4.6 Implications for the other phases

| Phase | What this classification requires |
|---|---|
| P2 – RBAC (Member 2) | No `SELECT` on `password_hash` for any role; Confidential columns exposed only through views; no `DELETE` on `fines` or `payments` for any role; the auditor is read-only; the accountant can update `fines.status` and insert into `payments`; librarians can insert members and manage reservations. |
| P3 – Authentication (Member 3) | Only the authentication process reads `password_hash`, through `password_verify()`. |
| P6 – Encryption (Member 5) | Encrypt `members.cin`, `members.address`, `members.date_of_birth`, `members.phone`, `staff.salary`, `staff.phone`, `payments.card_number` and `payments.card_holder`; add a hash column for `cin` so the `UNIQUE` constraint still works. |
| P7 – Auditing (Member 6) | Audit at least every change to `fines` and `payments`, every read of decrypted Confidential data, and every account status change. |
| P8 – Backup (Member 5) | Backups contain Critical and Confidential data: they must be encrypted or permission-restricted (`backups/` is git-ignored). |

## 4.7 Recommendation on card data

The schema stores full card numbers to demonstrate encryption in P6. In a real deployment, the payment-card industry rules (PCI DSS) recommend not keeping the full card number at all once the payment has been authorised. The preferred design would keep only the last four digits plus a token returned by the payment provider. This is listed in the final recommendations (Section 17).
