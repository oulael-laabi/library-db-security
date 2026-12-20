# P06 — Encryption at rest (evidence)

Migration: `sql/04_encryption.sql` (run via `scripts/encrypt_db.sh`).
App: `app/includes/crypto.php`, `app/includes/db.php`, `app/includes/members.php`.
Report: `docs/report/11_sensitive_data_protection.md`.

## What this proves
- The 8 sensitive columns (`members.cin/address/date_of_birth/phone`,
  `staff.salary/phone`, `payments.card_number/card_holder`) are stored as
  **AES-256-CBC ciphertext** (`VARBINARY`, format `IV || ciphertext`) —
  `SELECT HEX(col)` is unreadable.
- **Decrypted == original** for all 8 columns (35 values): a `diff` of the
  plaintext snapshot vs. the key-decrypted output is empty.
- CIN **uniqueness is preserved** through a **keyed** hash `cin_hash`
  (20 members → 20 distinct hashes), not a brute-forceable plain `SHA2(cin)`.
- Safety guards fire: run without keys → `ERROR 1644` (abort, no data loss);
  second run → `ERROR 1060` (idempotent, no double-encryption).

## Files
- `p6_encryption_test.txt` — transcript of the before/after test (Docker
  `p4mysql`, MySQL 8.0.46).

## How to reproduce
On the lab VM, after `01`/`02`/`03`:
```bash
# one-time: two independent keys, kept OUT of Git (keys/ is git-ignored)
openssl rand -hex 32 > keys/data.key     && chmod 600 keys/data.key
openssl rand -hex 32 > keys/cin_hash.key && chmod 600 keys/cin_hash.key

bash scripts/encrypt_db.sh        # applies sql/04_encryption.sql with the keys
```
Then `05`/`06` (audit) are installed, and the application decrypts on the fly.

## Not in Git
`keys/data.key` and `keys/cin_hash.key` (`keys/*`, `*.key`) are git-ignored — no
encryption key is ever committed.
