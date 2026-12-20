#!/usr/bin/env bash
# =====================================================================
# P8 - Verification d'une restauration
# Responsable : Membre 5
#
# Compare, table par table, le nombre de lignes (COUNT) ET l'empreinte
# du contenu (CHECKSUM TABLE) entre la base source et la base restauree.
# Sortie non nulle si une table differe.
#
# Usage :
#   bash scripts/verify_restore.sh
#   SRC_DB=library_db DST_DB=library_db_restore \
#     MYSQL="docker exec -i p4mysql mysql -uroot -prootpw" bash scripts/verify_restore.sh
# =====================================================================
set -euo pipefail

SRC_DB=${SRC_DB:-library_db}
DST_DB=${DST_DB:-library_db_restore}
MYSQL=${MYSQL:-sudo mysql}

q(){ $MYSQL -N -B -e "$1" 2>/dev/null; }

tables=$(q "SELECT table_name FROM information_schema.tables
           WHERE table_schema='$SRC_DB' AND table_type='BASE TABLE' ORDER BY table_name;")

fail=0
printf "%-16s %9s %9s %12s %12s  %s\n" "TABLE" "src_rows" "dst_rows" "src_cksum" "dst_cksum" "ETAT"
for t in $tables; do
  sc=$(q "SELECT COUNT(*) FROM \`$SRC_DB\`.\`$t\`;")
  dc=$(q "SELECT COUNT(*) FROM \`$DST_DB\`.\`$t\`;")
  sk=$(q "CHECKSUM TABLE \`$SRC_DB\`.\`$t\`;" | awk '{print $2}')
  dk=$(q "CHECKSUM TABLE \`$DST_DB\`.\`$t\`;" | awk '{print $2}')
  if [ "$sc" = "$dc" ] && [ "$sk" = "$dk" ]; then st="OK"; else st="FAIL"; fail=1; fi
  printf "%-16s %9s %9s %12s %12s  %s\n" "$t" "$sc" "$dc" "$sk" "$dk" "$st"
done

echo "----"
if [ "$fail" -eq 0 ]; then
  echo "RESULT: OK - la base restauree est identique a la source."
else
  echo "RESULT: FAIL - au moins une table differe."
  exit 1
fi
