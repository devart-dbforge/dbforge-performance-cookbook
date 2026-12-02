# Findings for case 2.1

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 2.1 – What does an unused index cost on INSERT?

- **Common belief:** "An index nobody reads is harmless."
- **Conditions:** `sales.big_orders`, 5M rows.
  - A – no nonclustered indexes.
  - B – the same table with ten nonclustered indexes that are not used by read queries in the tested workload. (893 MB in total).
  - Workload: `INSERT … SELECT` of 100,000 new orders in one statement. Warm cache, 11 runs.
- **Result:**

| Metric | A – no nonclustered indexes | B – 10 unused indexes | Change |
|---|---|---|---|
| Duration, ms | 293.6 (287.0–325.6) | 4,941.9 (4,453.5–5,919.8) | 16.8× longer (+1,583%) |
| CPU, ms | 276.3 | 4,996.9 | 18.1× |
| Rows per second | 340,600 | 20,200 | −94% |
| Logical reads | 49,806 | 3,283,972 | 66× |
| Log volume, MB | 23.9 | 126.9 | 5.3× (+103 MB) |
| Index space, MB | 0 | 893.4 | +893.4 |

- **Plans:**
  - A – Clustered Index Insert after a Sort.
  - B – a parallel wide (per-index) plan: Sequence over 10 Index Insert operators, each with its own Sort and Table Spool.
- **Decision rule:**
  - Drop or disable an index when its maintenance cost (write frequency × per-write overhead) exceeds its read benefit over a full business cycle.
  - Zero reads in usage statistics is a signal, not proof.
- **Finding (#finding-2-1):** Inserting 100,000 rows into a 5M-row table took 294 ms with no nonclustered indexes and 4,942 ms with 10 unused ones. That is 16.8× longer: throughput fell from 340,600 to 20,200 rows per second (−94%), and the INSERT wrote 5.3× more log (127 MB instead of 24 MB). Script: [case-2-1.sql](case-2-1.sql).
- **Spread notes:**
  - B 29.7% over 11 runs (4,453–5,920 ms). The work was identical in every run: 3,283,972–3,283,982 logical reads and 812 physical reads.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
