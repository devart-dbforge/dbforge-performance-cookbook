# Findings for case 4.2

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 4.2 – Does REORGANIZE update statistics?

- **Common belief:** "Any index maintenance refreshes statistics."
- **Conditions:**
  - The same stale-statistics setup as Case 4.1.
  - A – after `ALTER INDEX … REORGANIZE`.
  - B – then after `ALTER INDEX … REBUILD`.
  - Workload: the query from Case 4.1. The statistics' `last_updated` was captured after each operation.
- **Result:**

| Metric | A – after REORGANIZE | B – after REBUILD | Change |
|---|---|---|---|
| Statistics updated | No: `last_updated` stayed at the index creation time, before the 1M new rows | Yes, with a full scan | – |
| Estimated rows | 1 | 1,000,000 | – |
| Plan | Index Seek + Key Lookup | Clustered Index Scan (parallel) | – |
| Duration, warm, ms | 1,850 (1,770–1,853) | 261 (247–272) | 7.1× faster |
| Duration, cold, ms | 2,531 (2,437–2,569) | 713 (652–742) | 3.5× faster |
| Logical reads | 3,001,403 | 101,014 | 30× fewer |

- **Decision rule:**
  - If your maintenance relies on REORGANIZE, add an explicit statistics update to the same job. Otherwise a bad plan can survive maintenance.
- **Finding (#finding-4-2):** After REORGANIZE, the statistics were not updated and the query kept the bad plan: an estimate of 1 row, 1,000,000 key lookups and 1,850 ms. After REBUILD, the statistics were refreshed with a full scan and the query ran in 261 ms (7.1× faster). Script: [case-4-2.sql](case-4-2.sql).
- **Spread notes:** within 12.6%.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
