#!/usr/bin/env python3
"""Run a .sql file against the Synapse serverless SQL endpoint.

Pure-Python TDS (pytds), so there is no ODBC driver or sqlcmd dependency.
Splits the file into batches on lines that are exactly `GO`, substitutes the
@@DFS@@ and @@MKPW@@ placeholders from terraform outputs, and prints result
rows for any batch that returns some.

Usage: run_sql.py --database <db> --file <path.sql> [--tablefmt]
"""
import argparse
import subprocess
import sys

import certifi
import pytds


def tf_output(name, sensitive=False):
    out = subprocess.check_output(
        ["terraform", "-chdir=terraform", "output", "-raw", name],
        text=True,
    ).strip()
    return out


def batches(sql_text, dfs, mkpw):
    sql_text = sql_text.replace("@@DFS@@", dfs).replace("@@MKPW@@", mkpw)
    current = []
    for line in sql_text.splitlines():
        if line.strip().upper() == "GO":
            stmt = "\n".join(current).strip()
            if stmt:
                yield stmt
            current = []
        else:
            current.append(line)
    tail = "\n".join(current).strip()
    if tail:
        yield tail


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--database", required=True)
    ap.add_argument("--file", required=True)
    ap.add_argument("--tablefmt", action="store_true", help="pretty-print result rows")
    args = ap.parse_args()

    endpoint = tf_output("serverless_sql_endpoint")
    host = endpoint.replace("tcp:", "").split(",")[0]
    user = tf_output("sql_admin_login")
    password = tf_output("sql_admin_password")
    dfs = tf_output("storage_dfs_url")

    with open(args.file) as fh:
        sql_text = fh.read()

    # Synapse requires TLS; pytds only encrypts when handed a CA bundle.
    conn = pytds.connect(
        dsn=host, port=1433, user=user, password=password,
        database=args.database, autocommit=True, login_timeout=60, timeout=600,
        cafile=certifi.where(), validate_host=False,
    )
    with conn.cursor() as cur:
        for stmt in batches(sql_text, dfs, password):
            cur.execute(stmt)
            if cur.description:
                cols = [c[0] for c in cur.description]
                rows = cur.fetchall()
                widths = [max(len(str(c)), 14) for c in cols]
                print("    " + "  ".join(f"{c:<{w}}" for c, w in zip(cols, widths)))
                for row in rows:
                    print("    " + "  ".join(f"{str(v):<{w}}" for v, w in zip(row, widths)))
    conn.close()


if __name__ == "__main__":
    try:
        main()
    except pytds.Error as exc:
        print(f"SQL error: {exc}", file=sys.stderr)
        sys.exit(1)
