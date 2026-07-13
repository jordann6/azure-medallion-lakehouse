#!/usr/bin/env python3
"""Independently verify the medallion lake after scripts/demo.sh.

Queries the gold/silver external tables through serverless SQL and checks that
Parquet actually landed in ADLS via the az CLI.
"""
import json
import subprocess
import sys

import certifi
import pytds


def tf(name):
    return subprocess.check_output(
        ["terraform", "-chdir=terraform", "output", "-raw", name], text=True
    ).strip()


def az_parquet_count(account, filesystem, path):
    out = subprocess.check_output([
        "az", "storage", "fs", "file", "list", "--auth-mode", "login",
        "--account-name", account, "--file-system", filesystem,
        "--path", path, "-o", "json",
    ], text=True)
    files = json.loads(out)
    return sum(1 for f in files if f["name"].endswith(".parquet"))


def main():
    account = tf("storage_account")
    host = tf("serverless_sql_endpoint").replace("tcp:", "").split(",")[0]
    conn = pytds.connect(dsn=host, port=1433, user=tf("sql_admin_login"),
                         password=tf("sql_admin_password"), database="medallion",
                         autocommit=True, login_timeout=60, timeout=600,
                         cafile=certifi.where(), validate_host=False)

    def scalar(sql):
        with conn.cursor() as c:
            c.execute(sql)
            return c.fetchone()[0]

    failed = 0

    def check(label, ok, detail):
        nonlocal failed
        print(f"  {'PASS' if ok else 'FAIL'}  {label}: {detail}")
        if not ok:
            failed = 1

    print("1. Parquet landed in the silver and gold zones")
    s = az_parquet_count(account, "silver", "orders")
    g = az_parquet_count(account, "gold", "category_revenue")
    check("silver parquet files", s >= 1, f"count={s}")
    check("gold parquet files", g >= 1, f"count={g}")

    print("2. Silver kept every valid row (seed has no bad rows -> 20000)")
    n = scalar("SELECT COUNT_BIG(*) FROM dbo.silver_orders")
    check("silver row count", n == 20000, f"rows={n}")

    print("3. Silver -> gold revenue reconciles")
    gv = scalar("SELECT CAST(SUM(revenue) AS DECIMAL(18,2)) FROM dbo.gold_category_revenue")
    sv = scalar("SELECT CAST(SUM(line_total) AS DECIMAL(18,2)) FROM dbo.silver_orders")
    check("revenue totals", gv == sv, f"gold={gv} silver={sv}")

    print("4. Gold has one row per category/country pair (<= 30)")
    rows = scalar("SELECT COUNT_BIG(*) FROM dbo.gold_category_revenue")
    check("gold group rows", 1 <= rows <= 30, f"rows={rows}")

    conn.close()
    print()
    if failed:
        print("Some checks failed.")
        sys.exit(1)
    print("All checks passed.")


if __name__ == "__main__":
    main()
