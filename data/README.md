# Data

`online_retail_2009_2010.csv.gz` is the "Year 2009-2010" sheet of the **Online Retail II** dataset from the UCI Machine Learning Repository (Chen, 2019) - <https://archive.ics.uci.edu/dataset/502/online+retail+ii>.

It is the complete transaction log of a UK-based online giftware retailer, 1 December 2009 to 9 December 2010.

Nothing was dropped or edited: the archive file is an .xlsx, and it is stored here as a compressed CSV with the original rows and these columns renamed:

| Original | Here |
| --- | --- |
| InvoiceNo | invoice_no |
| StockCode | stock_code |
| Description | description |
| Quantity | quantity |
| InvoiceDate | invoice_date |
| Price | unit_price |
| Customer ID | customer_id |
| Country | country |

Two columns were added, and they are computed, not edited:

- `is_return` - 1 when the invoice number starts with `C` (the retailer's code for a cancellation).
- `line_revenue` - `quantity * unit_price` for the line, before any cleaning.

Cleaning happens in SQL (`sql/01_schema.sql`, the `sales` view), so the raw numbers stay available for the data-quality query:

- cancellations (`is_return = 1`) are excluded from the analysis but counted;
- lines with zero or negative quantity or price are excluded;
- lines with no customer id are excluded from customer-level analysis but counted, because they are 14% of revenue.

Rows: 525,461. Columns: 10.
