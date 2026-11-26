# Retail Sales Analysis: Superstore

I wanted a project that goes all the way from raw data to a dashboard, so I took the Superstore sample dataset and tried to answer one practical question: where does this business make money, and where does it lose it?

The short answer is discounts. Orders with a discount above 20% were only about 14% of all order lines, but they lost $135K. That is close to half of the $286K total profit.

![Dashboard](images/dashboard.png)

## The data

Superstore is a sample retail dataset (it started as Tableau's demo data and is mirrored on Kaggle), so it isn't a real company. It has 9,994 order lines from 5,009 orders and 793 customers, from January 2014 to December 2017.

Source: [add the Kaggle link you downloaded it from]

## What I did

1. **`clean_and_load.py`** reads the CSV, checks for missing values and duplicates (there were none), parses the dates and adds a few helper columns: order month, shipping days and a discount band. It saves a CSV for Power BI and a SQLite database for the SQL.
2. **`queries.sql`** has about 20 queries on the SQLite table. They use CTEs, window functions (`LAG`, `RANK`, running totals) and a join, and cover regions, products, discounts, customers and growth.
3. **`retail_sales_dashboard.pbix`** is the Power BI dashboard: KPI cards, sales and profit by month, sales by state, profit by sub-category, and margin by discount band, with filters for year, region, category and segment.

## What I found

**Discounts.** Margin falls as the discount grows:

| Discount | Margin |
|---|---|
| None | 29.5% |
| 1-20% | 11.9% |
| 21-40% | -15.3% |
| Over 40% | -77.4% |

The 1,393 lines above 20% (13.9% of all lines) lost $135K together.

**Loss-making products.** Three sub-categories lose money overall: Tables (-$17.7K), Bookcases (-$3.5K) and Supplies (-$1.2K). Tables and Bookcases are discounted heavily (26% and 21% on average). Supplies is only discounted 7.7% on average and still loses money, so discounts can't be the whole story there.

**Regions.** West has the best margin (14.9%). Central is the weakest at 7.9%, even though it is the third-largest region by sales. South sells less than Central but makes more profit.

**Seasonality.** September, November and December bring in 43% of all sales, and this repeats every year. January and February are the weakest months.

**Growth.** Sales grew 51% between 2014 and 2017 and profit grew 89%, so the margin improved from 10.2% to 12.7%.

**Products.** Technology has 8 of the 10 most profitable products. The Canon imageCLASS 2200 copier alone made $25.2K.

## Things to keep in mind

- It's sample data, so none of this says anything about a real business.
- There's no cost data, only profit per order line. I can see where money is lost but not why.
- The link between discounts and losses is a correlation. Binders have the highest average discount (37%) and still earn a 14.9% margin, so discounting isn't the only factor.
- I didn't run any significance tests.

## Run it yourself

You need Python with pandas (`pip install pandas`) and, for the SQL, [DB Browser for SQLite](https://sqlitebrowser.org/).

```
python clean_and_load.py "Sample - Superstore.csv"
```

Then open `superstore.db` in DB Browser and run the queries in `queries.sql` one at a time. To look at the dashboard, open the `.pbix` file in Power BI Desktop (Windows).

## Files

| File | What it is |
|---|---|
| `clean_and_load.py` | Cleans the data and builds the SQLite database |
| `queries.sql` | The SQL analysis |
| `retail_sales_dashboard.pbix` | Power BI dashboard |
| `images/dashboard.png` | Screenshot of the dashboard |

I left the dataset and the generated files out of the repo, since you can recreate them with the script.
