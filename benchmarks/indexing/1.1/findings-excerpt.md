# Findings for case 1.1

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 1.1 – How much does a missing index cost on a search column?

- **Common belief:** "The table is in memory anyway, so a scan is cheap enough."
- **Conditions:** `person.big_person`, 2M rows.
  - A – clustered primary key only.
  - B – plus a nonclustered index on `last_name`.
  - Query: equality search on `last_name`, 100 rows (0.005%). Cold and warm cache.
- **Result:**

| Metric | A – no index | B – index on last_name | Change |
|---|---|---|---|
| Duration, cold, ms | 504.9 (472.2–520.3) | 9.48 (8.05–10.24) | 53× faster |
| Duration, warm, ms | 235.1 (232.1–239.9) | 0.515 (0.514–0.527) | 456× faster |
| CPU, warm, ms | 235.0 | 0.515 | 456× less |
| Logical reads | 48,331 | 321 | 151× fewer |
| Index size, MB | – | 49.2 | +49.2 |

- **Plans:**
  - A – Clustered Index Scan.
  - B – Index Seek + Key Lookup (nested loops) for 100 rows.
- **Decision rule:** the index is worth it when:
  - the column is filtered by equality;
  - the filter returns a small share of rows;
  - the query runs more often than the table is bulk-loaded.
- **Finding (#finding-1-1):** On a 2M-row table, an equality search returning 0.005% of rows took 235 ms with a clustered index scan and 0.52 ms with an index seek on `last_name` (warm cache). That is 456× faster with 151× fewer logical reads. With a cold cache the gap was 53× (505 ms vs 9.5 ms). The index costs 49.2 MB. Script: [case-1-1.sql](case-1-1.sql).
- **Spread notes:** cold B 23.1% (8.05–10.24 ms). The variability is related to cold random I/O on the virtual disk, despite the identical physical read counts across runs.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
