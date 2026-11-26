"""Load the Superstore CSV, check data quality, add a few helper columns,
and save two things: a CSV for Power BI and a SQLite database for the SQL.

Usage:
    python clean_and_load.py "Sample - Superstore.csv"
"""
import sys
import sqlite3
import pandas as pd

path = sys.argv[1] if len(sys.argv) > 1 else "Sample - Superstore.csv"

# This copy of the file isn't UTF-8, so latin-1 is needed to read it.
df = pd.read_csv(path, encoding="latin-1")

print(f"Rows read:       {len(df)}")
print(f"Missing values:  {int(df.isna().sum().sum())}")
print(f"Duplicate rows:  {int(df.duplicated().sum())}")

# snake_case column names are easier to work with in SQL
df.columns = [c.strip().replace(" ", "_").replace("-", "_").lower() for c in df.columns]

df = df.drop_duplicates()
df["order_date"] = pd.to_datetime(df["order_date"])
df["ship_date"] = pd.to_datetime(df["ship_date"])

# Helper columns used later in SQL and Power BI
df["order_year"] = df["order_date"].dt.year
df["order_month"] = df["order_date"].dt.to_period("M").astype(str)   # e.g. 2016-11
df["ship_days"] = (df["ship_date"] - df["order_date"]).dt.days
df["profit_margin_pct"] = (df["profit"] / df["sales"] * 100).round(2)

# Discount bands. A 20% discount lands in "1-20%", so "21-40%" means above 20%.
bins = [-0.01, 0, 0.2, 0.4, 1.0]
labels = ["No discount", "1-20%", "21-40%", ">40%"]
df["discount_band"] = pd.cut(df["discount"], bins=bins, labels=labels).astype(str)

print(f"Rows after cleaning: {len(df)}")

df.to_csv("superstore_clean.csv", index=False)

# Dates are stored as text (YYYY-MM-DD) in SQLite so they sort correctly.
con = sqlite3.connect("superstore.db")
df.assign(order_date=df["order_date"].dt.strftime("%Y-%m-%d"),
          ship_date=df["ship_date"].dt.strftime("%Y-%m-%d")
          ).to_sql("orders", con, if_exists="replace", index=False)
con.close()
print("Saved superstore_clean.csv and superstore.db")
