# 13. Backup and Recovery

> Responsible: Member 5

## 13.1 Objective

A security incident, a disk failure or a faulty migration can destroy or
corrupt the database. The backup and recovery strategy (P8) guarantees
**availability** (the data can be restored) without weakening
**confidentiality** (a stolen backup must not leak the data it contains).
This is the direct answer to the availability requirements of Section 4 and to
requirement **C2**: *personal identifiers must stay unreadable even if a backup
is stolen.*

## 13.2 What is backed up

The backup is a **full logical dump** of `library_db` produced with
`mysqldump`:

- all nine tables with their data;
- the **triggers** of the audit system (P7, `sql/05_audit.sql`) — `--triggers`;
- the stored routines, if any — `--routines`;
- taken with `--single-transaction`, so the dump is a **consistent snapshot**
  of the InnoDB tables without locking the application out.

## 13.3 Why a backup is a sensitive asset

A dump of `library_db` contains the most sensitive data in the project:

- `users.password_hash` (**Critical**);
- the P6-encrypted columns (CIN, address, salary, card data) — as ciphertext,
  since the encryption key is *not* in the dump;
- `audit_log`, which records who did what.

Therefore a backup is treated as **as sensitive as the live database** and is
protected on three levels:

1. **Encryption at rest** — the dump is piped straight into
   `openssl enc -aes-256-cbc -pbkdf2 -salt`; the plaintext SQL is never written
   to disk.
2. **Restricted permissions** — the script runs with `umask 077` and applies
   `chmod 600` to the file; only the owner can read it.
3. **Key separation** — the backup key lives in `keys/backup.key`, which is
   git-ignored (`keys/*`, `*.key`) and must be stored on a **different medium**
   from the backups themselves. A backup and its key must never travel together.

No MySQL password appears on the command line (which `ps` would expose): the
scripts use a locally-authenticated account (`sudo mysqldump` on the lab VM).

## 13.4 Backup procedure — `scripts/backup.sh`

```
bash scripts/backup.sh
# -> backups/library_db_<timestamp>.sql.enc   (chmod 600, encrypted)
```

The output file begins with the `Salted__` header of OpenSSL and is otherwise
unreadable binary. `backups/` is git-ignored, so no backup is ever committed.

## 13.5 Recovery procedure — `scripts/restore.sh`

```
bash scripts/restore.sh backups/library_db_<timestamp>.sql.enc
```

The restore is **deliberately performed into a separate database**
(`library_db_restore` by default), never into production, for two reasons:

- the logical dump contains no `CREATE DATABASE`/`USE`, so a target database
  must be chosen explicitly;
- re-running `01_create_db.sql` would `DROP DATABASE library_db`; restoring
  beside it lets us compare the two and avoids destroying live data by mistake.

The encrypted file is decrypted with the backup key and streamed into the
target database in one pipe; the decrypted SQL never touches the disk.

## 13.6 Verification — `scripts/verify_restore.sh`

A restore is only trustworthy if it is checked. The script compares, table by
table, both the **row count** (`COUNT(*)`) and a **content fingerprint**
(`CHECKSUM TABLE`) between the source and the restored database, and exits
non-zero if any table differs.

Result of the tested cycle (backup -> restore -> verify):

```
TABLE             src_rows  dst_rows    src_cksum    dst_cksum  ETAT
books                   30        30     76588062     76588062  OK
copies                  57        57   1555716421   1555716421  OK
fines                   17        17   4004760996   4004760996  OK
loans                   64        64   2081474760   2081474760  OK
members                 20        20   2891982023   2891982023  OK
payments                 9         9   4163583193   4163583193  OK
reservations             7         7   1796596320   1796596320  OK
staff                    6         6   1833507263   1833507263  OK
users                   22        22   3985791729   3985791729  OK
RESULT: OK - la base restauree est identique a la source.
```

Identical checksums prove the restored data is **byte-for-byte** the same as the
source, not merely the same number of rows.

## 13.7 Operational recommendations

- **Schedule** the backup (e.g. a daily `cron` job) and keep a rolling history.
- Keep at least one **off-site / off-host** copy (3-2-1 rule: 3 copies, 2 media,
  1 off-site).
- **Rotate** the backup key periodically and re-encrypt, keeping the key history
  needed to read older backups.
- Run a **restore drill** regularly: a backup that has never been restored is
  not a backup.
- The backup key and the P6 data keys are independent; losing a P6 data key makes
  the encrypted columns unrecoverable even from a good backup, so both key sets
  must be in the key-management plan.

## 13.8 Summary

| Property | How it is met |
|---|---|
| Availability | Full consistent dump; tested restore into a separate DB |
| Confidentiality of backups | AES-256 encryption at rest + `chmod 600` + key stored apart |
| Integrity check | `COUNT` + `CHECKSUM TABLE` per table (`verify_restore.sh`) |
| No secret in Git | `keys/` and `backups/` git-ignored; no password on the CLI |
