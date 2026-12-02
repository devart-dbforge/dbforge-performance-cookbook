# Findings for case 6.4

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 6.4 – Is columnstore only for data warehouses?

- **Common belief:** "Columnstore is only for warehouses; an OLTP table doesn't need it."
- **Conditions:** `sales.big_orders`, 5M rows.
  - A – rowstore only.
  - B – plus a nonclustered columnstore index on (`order_status`, `total_amount`): 30.4 MB, 6 row groups, 5,000,000 rows.
  - Query: `SELECT order_status, SUM(total_amount), COUNT_BIG(*) … GROUP BY order_status` (4 groups). Cold and warm cache.
- **Result:**

| Metric | A – rowstore | B – nonclustered columnstore | Change |
|---|---|---|---|
| Duration, cold, ms | 531.4 (479.9–543.8) | 52.9 (52.4–56.0) | 10× faster |
| Duration, warm, ms | 158.3 (156.1–159.7) | 8.38 (7.64–12.16) | 18.9× faster |
| CPU, warm, ms | 617.9 | 8.37 | 74× less |
| Logical reads, warm | 84,004 | 4,021 | 21× fewer |
| Execution mode | Batch (batch mode on rowstore, parallel) | Batch (serial) | – |
| Index size, MB | – | 30.4 | +30.4 |

- **Decision rule:** add a nonclustered columnstore index to an OLTP table when reporting aggregates over many rows run regularly against it and the write rate allows the delta store to keep up.
- **Finding (#finding-6-4):** On a 5M-row OLTP table, an aggregate by status ran 18.9× faster with a nonclustered columnstore index (8.4 ms vs 158 ms warm; 10× cold) at 30.4 MB of extra space. Variant A already ran in batch mode on rowstore with a parallel plan. The gain comes from reading two compressed columns instead of the whole row, not from batch mode. Script: [case-6-4.sql](case-6-4.sql).
- **Spread notes:** warm B 53.9%: one run at 12.2 ms, the others 7.6–8.5 ms.
- **Not measured:** the write cost of the columnstore (delta store, tuple mover) was outside the scope of this test.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
