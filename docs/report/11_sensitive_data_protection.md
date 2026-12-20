# 11. Sensitive Data Protection (Encryption at Rest)

> Responsible: Member 5

## 11.1 Objective

Role-based access control (P2) protects the data while the database is running,
but it does nothing if the **database files or a backup are stolen**. P6 closes
that gap by encrypting the most sensitive columns at rest, so that a stolen copy
of `library_db` yields only ciphertext. This is the direct implementation of
requirement **C2** of Section 4.

## 11.2 What is encrypted

Eight columns, chosen from the classification in Section 4 (Confidential and
Financial-highest):

| Table | Columns |
|---|---|
| `members` | `cin`, `address`, `date_of_birth`, `phone` |
| `staff` | `salary`, `phone` |
| `payments` | `card_number`, `card_holder` |

`users.password_hash` is **not** encrypted here: it is already a one-way bcrypt
hash (P3), and no role can read it (P2). Encryption would add nothing.

## 11.3 Algorithm and storage format

- **AES-256-CBC** with a **random 16-byte IV per value**, computed in MySQL with
  `AES_ENCRYPT` / `AES_DECRYPT` (`block_encryption_mode = 'aes-256-cbc'`).
- Each value is stored as `VARBINARY` in the form **`IV (16 bytes) || ciphertext`**;
  the IV is read back as the first 16 bytes at decryption time. A random IV means
  two equal plaintexts produce different ciphertexts, so an attacker cannot even
  tell which members share a city or a birth date.
- The column **names are unchanged** (only the type becomes `VARBINARY`), so the
  column-level grants of P2 are preserved. Sizes account for the IV plus
  block padding, in UTF-8 bytes (e.g. `address` → `VARBINARY(1040)`).
- The encryption key lives in `keys/data.key` (64 hex characters = 32 bytes),
  which is **git-ignored**. It is never written in a SQL file, a view, or on a
  command line.

## 11.4 Keeping the CIN unique — a keyed hash

The CIN carries a `UNIQUE` constraint. A random IV makes the ciphertext
non-deterministic, so uniqueness cannot be enforced on the encrypted value. We
add a column `cin_hash` and move the `UNIQUE` constraint to it.

A plain `SHA2(cin)` would be unsafe: a CIN is only about two letters and six
digits (~10⁹ values), which an attacker holding the database could hash
exhaustively in seconds to recover every CIN. We therefore use a **keyed hash**
(a pepper):

```sql
cin_hash = SHA2(CONCAT(@hk, UPPER(TRIM(cin))), 256)
```

`@hk` is a **second, independent key** stored in `keys/cin_hash.key`. Without it
the hash cannot be reproduced or brute-forced. The CIN is normalised
(`UPPER`/`TRIM`) before hashing so the uniqueness check is stable.

## 11.5 Migration — `sql/04_encryption.sql` via `scripts/encrypt_db.sh`

The migration is run **once**, after `01`/`02`/`03` and **before** `05`/`06`.
It is never run directly: `scripts/encrypt_db.sh` reads the two keys from `keys/`
and feeds them to the SQL as session variables **through stdin**, so they never
appear in `ps` or in the file:

```
bash scripts/encrypt_db.sh
```

The script, in order:
1. **Aborts if the keys are missing** (`@k`/`@hk` NULL or `@k` ≠ 32 bytes),
   otherwise `AES_ENCRYPT(…, NULL, …)` would silently return NULL and destroy the
   data (guard raises `ERROR 1644`).
2. Computes `cin_hash` from the still-plaintext CIN, then moves the uniqueness
   constraint to it.
3. Drops `ck_staff_salary` (a numeric check invalid on binary), changes the eight
   columns to `VARBINARY`, and keeps `ck_pay_card` (a NULL stays NULL).
4. Encrypts the existing rows with a **per-(row, column) IV**, using a temporary
   `_iv` column re-randomised before each column (avoiding the undefined
   evaluation order of user variables in a single statement).
5. Is **idempotent by failure**: a second run stops at `ADD COLUMN cin_hash`
   (`ERROR 1060`), so data is never double-encrypted.

## 11.6 Application integration

- **`app/includes/db.php`** sets `block_encryption_mode = 'aes-256-cbc'` on
  **every** application connection (via `MYSQL_ATTR_INIT_COMMAND`), not only during
  the migration — on the default `aes-128-ecb`, `AES_DECRYPT` would return NULL.
- **`app/includes/crypto.php`** loads the key from `keys/data.key` and provides the
  decryption SQL expression (and a PHP-side `openssl` equivalent). It contains no
  key.
- The only place the application currently **reads** an encrypted column is the
  librarian members list. `members_list()` decrypts `phone` **inside the query**,
  with the key **bound as a parameter** so it never goes into the view
  `v_librarian_members`:

  ```sql
  SELECT …, CONVERT(AES_DECRYPT(SUBSTRING(phone,17), :dk, SUBSTRING(phone,1,16))
                    USING utf8mb4) AS phone, …
  FROM v_librarian_members …
  ```

  The key stays in the application, never in the database definition or in Git.

## 11.7 What this defends against

- **Stolen database files / stolen backup (C2).** The attacker gets `VARBINARY`
  ciphertext and two independent keys are needed (data key for the columns, pepper
  for the CIN hash); neither is in the dump (see P8) or in Git.
- **Defence in depth.** P6 complements, it does not replace, P2 (views hide the
  columns from roles that do not need them) and P7 (changes are audited). A
  database compromise now has to defeat RBAC *and* obtain the keys.
- Data **in transit** is covered separately (C5): MySQL listens on `127.0.0.1`
  and TLS can be required (P9).

## 11.8 Verification

Tested end-to-end in Docker (MySQL 8.0.46); evidence in
`evidence/P06_chiffrement/p6_encryption_test.txt`:

- stored values are **ciphertext** (`SELECT HEX(cin)` is unreadable);
- **every** decrypted value equals the original plaintext, for all 8 columns
  (35 values): a byte-for-byte `diff` of the plaintext snapshot against the
  key-decrypted output is empty;
- CIN **uniqueness preserved** (20 members → 20 distinct `cin_hash`);
- both safety guards fire (no-key abort, second-run abort).

## 11.9 Limitations and future work

- The application does not currently **create** members or **update** `phone`
  through the model, so no write path needs encryption yet; when it does, it must
  call `crypto_encrypt()` and recompute `cin_hash` (the `role_librarian`
  table-level `INSERT` already covers the `cin_hash` column).
- `cin`, `address`, `date_of_birth`, `card_number` and `card_holder` have **no
  application read path** (they are hidden by every P2 view), so there is no
  decrypted-read to audit for them; only the librarian’s `phone` read is a
  candidate for a P7 `ACCESS_SENSITIVE` entry, left as a P7 follow-up.
- Both key files (`keys/data.key`, `keys/cin_hash.key`) must be in the
  key-management and backup plan **separately** from the database (P8): losing a
  key makes the affected data unrecoverable.
