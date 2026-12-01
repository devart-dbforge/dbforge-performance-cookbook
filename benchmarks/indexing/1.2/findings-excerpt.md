# Findings for case 1.2

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 1.2 – Why is TOP 100 … ORDER BY slow without an index?

- **Common belief:** "TOP 100 limits the work to 100 rows."
- **Conditions:** `sales.big_orders`, 5M rows.
  - A – clustered key only.
  - B – plus a nonclustered index on `order_date`.
  - Query: `TOP (100) … ORDER BY order_date DESC, order_id DESC`. Cold and warm cache.
- **Result:**

| Metric | A – no index | B – index on order_date | Change |
|---|---|---|---|
| Duration, cold, ms | 582.1 (565.3–590.8) | 16.7 (15.8–18.3) | 35× faster |
| Duration, warm, ms | 337.9 (330.5–340.8) | 0.476 (0.452–0.525) | 710× faster |
| CPU, warm, ms | 1,326.5 | 0.476 | 2,787× less |
| Logical reads | 84,004 | 321 | 262× fewer |
| Memory grant, KB | 1,024 | 0 | – |

- **Plans:**
  - A – parallel Clustered Index Scan of all 5M rows, then a Sort (Top N) and Top.
  - B – ordered Index Scan of `order_date`, which stops after 100 rows, + Key Lookup.
- **Decision rule:** the index is worth it when a "latest N" or "top N" query runs often. Without an index in the sort order, SQL Server reads and sorts every row to return the first 100.
- **Finding (#finding-1-2):** Without an index on `order_date`, a TOP 100 query read all 5M rows (84,004 pages) and needed a 1 MB memory grant for a Top N Sort. In the captured actual plan, the sort operator used about 790 ms of CPU on top of the 739 ms spent scanning. With the index, the query read 321 pages and finished in 0.48 ms warm: 710× faster (35× with a cold cache). Script: [case-1-2.sql](case-1-2.sql).
- **Spread notes:** B cold 15.1% (2.5 ms absolute, cold reads) and B warm 15.3% (73 µs).
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
