#!/usr/bin/env bash
# Drive the medallion lakehouse end to end on Synapse serverless SQL:
#   1. land synthetic CSV in the bronze zone (ADLS Gen2)
#   2. ensure the medallion database + access plumbing exist
#   3. CETAS bronze CSV -> silver Parquet -> gold Parquet
#   4. query the gold zone
#
# Idempotent. Retries wrap the storage upload and the CETAS build because the
# managed-identity RBAC grants can take a couple of minutes to propagate after
# terraform apply.
set -euo pipefail
cd "$(dirname "$0")/.."

# shellcheck disable=SC1091
source .venv/bin/activate

ACCOUNT="$(terraform -chdir=terraform output -raw storage_account)"
run_sql() { python3 scripts/run_sql.py "$@"; }

retry() { # retry <tries> <sleep> <cmd...>
  local tries="$1" nap="$2"; shift 2
  local n=1
  until "$@"; do
    if (( n >= tries )); then return 1; fi
    echo "    attempt $n failed; waiting ${nap}s for RBAC/endpoint..." >&2
    sleep "$nap"; ((n++))
  done
}

echo "==> 1/4  Landing synthetic orders in bronze/orders/"
mkdir -p data
[[ -f data/orders.csv ]] || python3 scripts/gen_data.py data/orders.csv
retry 6 20 az storage fs file upload --auth-mode login --account-name "$ACCOUNT" \
  --file-system bronze --path orders/orders.csv --source data/orders.csv --overwrite --only-show-errors
echo "    uploaded."

echo "==> 2/4  Ensuring medallion database + access plumbing"
run_sql --database master --file sql/01_database.sql 2>/dev/null || echo "    database already exists."
retry 6 20 run_sql --database medallion --file sql/02_setup.sql
echo "    credential, data source, and file format ready."

echo "==> 3/4  CETAS: bronze CSV -> silver Parquet -> gold Parquet"
# Clear prior CETAS output so the LOCATION folders are empty.
az storage fs directory delete --auth-mode login --account-name "$ACCOUNT" \
  --file-system silver --name orders -y --only-show-errors 2>/dev/null || true
az storage fs directory delete --auth-mode login --account-name "$ACCOUNT" \
  --file-system gold --name category_revenue -y --only-show-errors 2>/dev/null || true
retry 6 20 run_sql --database medallion --file sql/03_build.sql
echo "    silver_orders and gold_category_revenue written as Parquet."

echo "==> 4/4  Query gold: top 10 category/country by revenue"
run_sql --database medallion --file sql/04_query.sql --tablefmt

echo
echo "Demo complete. Run scripts/validate.sh to verify the lake state."
