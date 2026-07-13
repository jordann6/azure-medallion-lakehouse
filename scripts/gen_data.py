#!/usr/bin/env python3
"""Generate synthetic ecommerce orders CSV for the bronze zone (seed=42)."""
import csv
import random
import sys
from datetime import date, timedelta

ROWS = 20_000
CATEGORIES = ["electronics", "apparel", "home", "grocery", "toys", "books"]
COUNTRIES = ["US", "CA", "GB", "DE", "AU"]

random.seed(42)
start = date(2025, 1, 1)


def main(out_path: str) -> None:
    with open(out_path, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["order_id", "customer_id", "order_date", "product_category",
                    "quantity", "unit_price", "country"])
        for i in range(1, ROWS + 1):
            w.writerow([
                i,
                random.randint(1, 4000),
                (start + timedelta(days=random.randint(0, 119))).isoformat(),
                random.choice(CATEGORIES),
                random.randint(1, 5),
                round(random.uniform(4.99, 899.99), 2),
                random.choice(COUNTRIES),
            ])
    print(f"wrote {ROWS} rows to {out_path}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "data/orders.csv")
