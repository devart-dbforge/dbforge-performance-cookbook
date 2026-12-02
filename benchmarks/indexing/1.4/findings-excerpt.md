# Findings for case 1.4

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 1.4 – Can SQL Server use an index for LIKE searches?

- **Common belief:** "LIKE always scans the whole table."
- **Conditions:** `production.big_products`, 2M rows.
  - A – clustered key only.
  - B – plus a nonclustered index on `name`.
  - Queries:
    - prefix search `LIKE 'Gravel-00012%'` (10 rows);
    - leading wildcard `LIKE '%-00012%'` (100 rows) on both states.
  - Cold and warm cache.
- **Result:**

| Metric | A – prefix, no index | B – prefix, index | A – leading %, no index | B – leading %, index |
|---|---|---|---|---|
| Duration, warm, ms | 245.5 (241.1–249.4) | 0.030 (0.028–0.052) | 229.6 (227.3–240.2) | 185.5 (182.9–190.1) |
| Duration, cold, ms | 413.1 | 1.05 | 424.7 | 228.0 |
| Logical reads | 34,541 | 3 | 34,541 | 6,837 |
| Plan operator | Clustered Index Scan | Index Seek | Clustered Index Scan | Index Scan |

- **Decision rule:**
- A fixed-prefix LIKE pattern allows an index seek.
- A leading-wildcard pattern generally requires a scan, although scanning a narrower index may still improve performance.
- **Finding (#finding-1-4):** A prefix LIKE search over 2M products ran 8,182× faster with an index on `name` (245 ms vs 0.030 ms warm; 3 logical reads instead of 34,541). The same index made a leading-wildcard search only 19% faster (230 ms vs 186 ms warm), because the index can only be scanned. It reads 5× fewer pages than the table, but every row still has to be tested. Script: [case-1-4.sql](case-1-4.sql).
- **Spread notes:** prefix B cold 19.7% and warm 80%, at absolute spreads of 0.21 ms and 24 µs. The comparison metric is logical reads (34,541 vs 3), which are identical in every run.
- **Plans:** [A-prefix-1](plans/A-prefix-1.sqlplan), [B-prefix-1](plans/B-prefix-1.sqlplan), [A-leading-1](plans/A-leading-1.sqlplan), [B-leading-1](plans/B-leading-1.sqlplan).
