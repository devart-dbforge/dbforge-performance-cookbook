# Findings for case 2.3

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 2.3 – How much do extra indexes slow down UPDATE?

- **Common belief:** "Updating one column only touches the table row."
- **Conditions:** `sales.big_orders`.
  - A – no index contains `order_status`.
  - B – three nonclustered indexes contain `order_status` as key or INCLUDE column (207.7 MB).
  - Workload: `UPDATE` of `order_status` for 100,000 rows in an `order_id` range. Warm cache, 5 runs.
- **Result:**

| Metric | A – column not indexed | B – column in 3 indexes | Change |
|---|---|---|---|
| Duration, ms | 118 (115–119) | 6,021.8 (5,848.9–6,389.3) | 51× longer (+5,003%) |
| CPU, ms | 118 | 6,018.4 | 51× |
| Logical reads | 1,674 | 2,473,061 | 1,477× |
| Log volume, MB | 10.3 | 68.2 | 6.7× (+565%) |
| Rows per second | 847,500 | 16,600 | −98% |
| Extra space, MB | 0 | 207.7 | +207.7 |

- **Plans:**
  - A – a single Clustered Index Update.
  - B – a wide plan: Split → Clustered Index Update, then for each of the three indexes Sort → Filter → Table Spool → Index Update.
  - Changes to index key columns may require deleting and reinserting index entries, while changes to included columns require updating the corresponding index data. 
- **Decision rule:**
  - Every index that contains an updated column is updated too, as a delete plus an insert of the index row.
  - Keep frequently updated columns out of index keys and INCLUDE lists unless a query needs them there.
- **Finding (#finding-2-3):** Updating one column in 100,000 rows wrote 10.3 MB of log when the column was in no index and 68.2 MB when it was in three. That is 6.7× more log, and the duration was 51× longer (118 ms vs 6,022 ms). Script: [case-2-3.sql](case-2-3.sql).
- **Spread notes:** within 9%.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
