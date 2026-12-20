# P08 — Backup & Recovery (evidence)

Scripts: `scripts/backup.sh`, `scripts/restore.sh`, `scripts/verify_restore.sh`.
Report: `docs/report/13_backup_recovery.md`.

## What this proves
- The database is backed up as an **encrypted** file (OpenSSL AES-256, `Salted__`
  header → unreadable) with restricted permissions (`umask 077` + `chmod 600`).
- The backup can be **restored into a dedicated database** (`library_db_restore`),
  never over production.
- The restore is **verified**: row `COUNT(*)` *and* `CHECKSUM TABLE` match for
  every table → the data is byte-for-byte identical to the source.

## Files
- `p8_backup_test.txt` — full transcript of one backup → restore → verify cycle
  (Docker `p4mysql`, MySQL 8.0.46). All 9 tables `OK`.

## How to reproduce
On the lab VM (ext4, where `chmod 600` is enforced):
```bash
# one-time: create the backup key, kept OUT of Git and apart from backups
openssl rand -base64 48 > keys/backup.key && chmod 600 keys/backup.key

bash scripts/backup.sh
bash scripts/restore.sh backups/library_db_<timestamp>.sql.enc
bash scripts/verify_restore.sh
```
For the Docker environment, prefix with the connection override, e.g.
`MYSQLDUMP="docker exec -i p4mysql mysqldump -uroot -prootpw" bash scripts/backup.sh`.

## Not in Git
`keys/backup.key` (`keys/*`, `*.key`) and the `backups/*.sql.enc` files are
git-ignored — no key and no backup is ever committed.
