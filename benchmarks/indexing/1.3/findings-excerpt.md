# Findings for case 1.3

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 1.3 – Does a date-range query need its own index?

- **Common belief:** "The clustered primary key is enough for most queries."
- **Conditions:** `sales.big_orders`, 5M rows.
  - A – clustered key on `order_id` only.
  - B – plus a nonclustered index on `order_date`.
  - Query: one-week range, 31,875 rows (0.6%). Cold and warm cache.
- **Result:**

| Metric | A – no index | B – index on order_date | Change |
|---|---|---|---|
| Duration, cold, ms | 465.2 (462.1–477.8) | 7.15 (7.08–7.44) | 65× faster |
| Duration, warm, ms | 119.7 (118.6–122.3) | 5.36 (5.29–5.55) | 22× faster |
| CPU, warm, ms | 471.8 (parallel scan) | 5.36 | 88× less |
| Logical reads | 84,004 | 68 | 1,235× fewer |
| Physical reads, cold | 83,470 | 95 | 879× fewer |
| Index size, MB | – | 77.2 | +77.2 |

- **Plans:**
  - A – parallel Clustered Index Scan; CPU is about 4× duration on 4 vCPUs.
  - B – Index Seek.
  - The index covers the query, because the clustered key is part of every nonclustered index.
- **Decision rule:** the index is worth it when range queries on the column run regularly and return well under the share of rows at which a scan becomes cheaper.
- **Finding (#finding-1-3):** A one-week range over 5M orders read 84,004 pages with a full clustered scan and 68 pages with a range seek on `order_date`. That is 1,235× fewer reads and a 65× shorter cold-cache duration (465 ms vs 7.1 ms). The index costs 77.2 MB. Script: [case-1-3.sql](case-1-3.sql).
- **Spread notes:** all variants are within 5.1%.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
