# Findings for case 6.1

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 6.1 – Are INCLUDE columns free?

- **Common belief:** "INCLUDE columns make reads faster at no real cost."
- **Conditions:** `sales.big_orders`, 5M rows.
  - A – a nonclustered index on `order_date`.
  - B – a nonclustered index on `order_date` with INCLUDE (`order_status`, `total_amount`).
  - Workloads:
    - read: one day of orders with `order_status` and `total_amount` (4,553 rows), cold and warm;
    - write: `UPDATE` of `total_amount` for 100,000 rows, warm.
- **Result:**

| Metric | A – key only | B – with INCLUDE | Change |
|---|---|---|---|
| Read duration, warm, ms | 13.63 (12.79–13.78) | 1.046 (1.011–1.056) | 13× faster |
| Read duration, cold, ms | 30.3 (27.8–31.6) | 2.32 (2.24–3.06) | 13× faster |
| Read logical reads | 14,527 | 19 | 765× fewer |
| Plan | Index Seek + 4,553 Key Lookups | Index Seek | – |
| UPDATE duration, ms | 109 (107–111) | 2,556.0 (2,499.7–2,681.5) | +2,245% (23×) |
| UPDATE log, MB | 10.3 | 31.3 | +206% |
| Index size, MB | 77.2 | 125.6 | +63% |

- **Write plans:**
  - In A the UPDATE touches only the clustered index: `total_amount` is not included in any nonclustered index.
  - In B every changed row is also moved in `ix_cov`, through Split, Sort, Filter and an Index Update.
- **Decision rule:**
  - INCLUDE pays off when (read saving per execution × read frequency) > (extra write cost per update × update frequency).
  - The break-even point in this test is about 195 reads per 100,000-row UPDATE (warm cache), or 88 with a cold cache. That is roughly one read for every 500 updated rows.
- **Finding (#finding-6-1):** Adding two INCLUDE columns removed 4,553 key lookups and cut reads 765-fold: 13× faster, 13.6 ms → 1.05 ms warm. It made an UPDATE of an included column 23× slower (109 ms → 2,556 ms) with 206% more log, and the index grew by 63%.
  - The read saving is 12.6 ms per execution; the write cost is 2,447 ms per 100,000 updated rows.
  - The index pays off above about 195 reads per 100,000-row update.
  - Script: [case-6-1.sql](case-6-1.sql).
- **Spread notes:** read cold B 35.5% (2.24–3.06 ms): one run at 3.06 ms, cold reads.
- **Plans:** [A-read-1](plans/A-read-1.sqlplan), [B-read-1](plans/B-read-1.sqlplan), [A-write-1](plans/A-write-1.sqlplan), [B-write-1](plans/B-write-1.sqlplan).
