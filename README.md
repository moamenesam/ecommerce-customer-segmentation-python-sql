# E-commerce Customer Segmentation and Retention (Python + SQL)

An RFM segmentation and retention analysis of **525,461 transaction lines** from a UK online retailer, with Python for loading and reporting and SQL for every calculation.

The question: **who are the customers worth keeping, and how quickly is the business losing the rest?**

## Business question

The retailer has 4,312 identified customers and one year of orders. Marketing wants to know:

1. How concentrated is revenue across the customer base?
2. Which customers are champions, which are slipping away, and which are already gone?
3. How well does a cohort of new customers survive after their first month?
4. Where is the data itself unreliable?

## Data

- **Source:** UCI Machine Learning Repository, *Online Retail II* (Chen, 2019) - <https://archive.ics.uci.edu/dataset/502/online+retail+ii>
- **File:** `data/online_retail_2009_2010.csv.gz` - the "Year 2009-2010" sheet, 525,461 rows, 1 Dec 2009 to 9 Dec 2010, all original rows kept. See `data/README.md` for the column mapping and the two derived columns.
- **What it is:** every line of every invoice from a UK-based online giftware wholesaler, with invoice number, stock code, quantity, price, timestamp, customer id and country.

Cleaning is done in SQL, not in the loader, so the excluded rows can still be counted:

| Filter | Rows affected | Value |
| --- | --- | --- |
| Cancellations (`is_return = 1`) | 10,206 | -629,855.37 |
| Lines with no customer id | 103,901 | 1,473,888.75 |
| Valid, attributed sale lines | 511,565 | - |

## How to run it

```bash
pip install -r requirements.txt
python analysis.py
```

The script loads the compressed CSV into `data/retail.db` (SQLite), runs `sql/01_schema.sql` to build the `sales`, `rfm`, `rfm_scored` and `rfm_segments` views, then runs every named query in `sql/analysis_queries.sql` and writes each result to `results/<name>.csv`.

Runtime: about 6 seconds on a laptop.

## What the analysis found

**1. One year of trading: 19,213 orders, 4,312 customers, 8,832,003.26 in revenue.** Average order value 459.69, average customer value 2,048.24.

**2. Revenue is extremely concentrated.**

| Customer decile (by spend) | Customers | Revenue | Share | Cumulative share |
| --- | --- | --- | --- | --- |
| 1 (top 10%) | 431 | 5,284,199.04 | 59.83% | 59.83% |
| 2 | 431 | 1,203,100.68 | 13.62% | 73.45% |
| 3 | 431 | 756,000.27 | 8.56% | 82.01% |
| 4 | 431 | 519,235.65 | 5.88% | 87.89% |
| 5 | 432 | 363,480.39 | 4.12% | 92.01% |

The top 10% of customers produce 59.83% of revenue; the bottom half produces 7.99%. Losing one champion costs about 40 average customers.

**3. Two thirds of customers ordered more than once, but a third never came back.** 1,419 customers (32.91%) placed exactly one order; 242 (5.61%) placed 13 or more and account for 6,298 of the 19,213 orders.

**4. The RFM segments are lopsided in the way a wholesale business should be.**

| Segment | Customers | % of customers | Revenue | % of revenue | Avg days since last order | Avg orders | Avg value |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Champions | 1,068 | 24.77% | 5,879,805.86 | **66.57%** | 13 | 10.7 | 5,505.44 |
| Loyal | 843 | 19.55% | 1,247,624.24 | 14.13% | 38 | 3.8 | 1,479.98 |
| At risk | 675 | 15.65% | 1,117,351.37 | 12.65% | 144 | 3.8 | 1,655.34 |
| Hibernating | 1,051 | 24.37% | 357,288.50 | 4.05% | 211 | 1.1 | 339.95 |
| Needs attention | 332 | 7.70% | 119,023.82 | 1.35% | 51 | 1.2 | 358.51 |
| New / promising | 343 | 7.95% | 110,909.47 | 1.26% | 18 | 1.3 | 323.35 |

Champions are a quarter of the customers and two thirds of the money. **At risk** is the interesting group: 675 customers, 1,117,351.37 of past revenue, averaging 144 days since their last order. They are not lost yet - they used to buy like Loyal customers (3.8 orders each, 1,655 average value) and simply stopped.

**5. Retention decays fast, and seasonality hides part of it.** Of the 955 customers who first bought in December 2009, 337 (35.3%) bought again the next month, 319 the month after, and 406 (42.5%) in month three - the March rise is the retailer's seasonal buying cycle, not a recovery. By month six, 360 (37.7%) were still active.

**6. Growth in the second half came from existing customers, not new ones.** In November 2010, 1,282 returning customers ordered against 325 new ones. New customer acquisition fell from 443 in March to 162 in August and never recovered; revenue still rose because returning customers grew from 614 to 1,282 over the same period.

**7. The busiest months are September to November.** November 2010 was the peak: 2,587 orders, 1,607 active customers, 1,172,336.04 revenue. December 2010 shows 311,878.00 because the file stops on 9 December.

**8. The data has two holes worth knowing about.** 103,901 lines (19.8%) carry no customer id and hold 1,473,888.75 of revenue - real money that no segmentation can see. And 10,206 cancellation lines worth -629,855.37 are 6.7% of gross sales, a return rate high enough to matter for forecasting.

## Recommendations

1. **Protect the top 10%.** 431 customers carry 59.83% of revenue; an account manager on that list is worth more than any acquisition campaign.
2. **Win back the 675 at-risk customers first.** They hold 1,117,351.37 of proven spend and average 144 days of silence - still recent enough to react to an email.
3. **Stop treating one-order customers as customers.** A third of the base bought once; the second order is the real conversion event.
4. **Plan stock and staff around September-November.** The peak is 1.7x the average month.
5. **Fix the missing customer ids at the till.** 19.8% of lines cannot be attributed, which silently understates every customer metric.

## Limitations

- One year of data, so "recency" is measured against 9 December 2010 and a customer who last bought in January looks inactive for reasons that include the observation window.
- The retailer is a wholesaler: many "customers" are shops buying in bulk, so frequency and value are far higher than in retail-consumer datasets and the segment thresholds reflect that.
- RFM scores are quintiles of this customer base, not absolute standards; they are not comparable with another company's scores.
- No cost, margin or marketing-spend data, so revenue is used as the value proxy.
- Returns are excluded from the analysis and reported separately; a net-revenue view would lower the figures slightly.

## Files

```
ecommerce-customer-segmentation-python-sql/
├── analysis.py                 loads the data, runs every query, writes results/
├── requirements.txt
├── data/
│   ├── online_retail_2009_2010.csv.gz   525,461 transaction lines
│   └── README.md                        source, column mapping, derived columns
├── sql/
│   ├── 01_schema.sql           table, cleaning view, RFM views
│   └── analysis_queries.sql    ten named analysis queries
├── results/                    one CSV per query (generated)
└── README.md
```
