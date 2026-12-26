"""
RFM segmentation and retention analysis of the Online Retail II dataset.

Run:  python analysis.py

It loads the compressed CSV into a local SQLite database, builds the views in
sql/01_schema.sql, then runs every named query in sql/analysis_queries.sql and
writes each result to results/<name>.csv.
"""

import sqlite3
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data" / "online_retail_2009_2010.csv.gz"
DB = ROOT / "data" / "retail.db"
SCHEMA = ROOT / "sql" / "01_schema.sql"
QUERIES = ROOT / "sql" / "analysis_queries.sql"
RESULTS = ROOT / "results"


def build_database() -> sqlite3.Connection:
    df = pd.read_csv(DATA, parse_dates=["invoice_date"])
    con = sqlite3.connect(DB)
    con.executescript(SCHEMA.read_text())
    df.to_sql("raw_sales", con, if_exists="append", index=False)
    con.commit()
    return con


def named_queries(path: Path):
    blocks, name, buf = [], None, []
    for line in path.read_text().splitlines():
        if line.strip().lower().startswith("-- name:"):
            if name:
                blocks.append((name, "\n".join(buf).strip()))
            name = line.split(":", 1)[1].strip()
            buf = []
        elif name:
            buf.append(line)
    if name:
        blocks.append((name, "\n".join(buf).strip()))
    return [(n, q.rstrip(";")) for n, q in blocks if q.strip()]


def main() -> int:
    if not DATA.exists():
        print(f"missing data file: {DATA}")
        return 1
    RESULTS.mkdir(exist_ok=True)
    con = build_database()
    for name, query in named_queries(QUERIES):
        df = pd.read_sql_query(query, con)
        df.to_csv(RESULTS / f"{name}.csv", index=False)
        print(f"\n=== {name} ===")
        print(df.to_string(index=False))
    con.close()
    print(f"\nresults written to {RESULTS}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
