# Findings for case 4.1

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 4.1 – How much do stale statistics cost?

- **Common belief:** "Auto-update statistics keeps plans correct."
- **Conditions:** `sales.big_orders`.
  - A – an index on `order_status`, created `WITH (STATISTICS_NORECOMPUTE = ON)`. Then 1,000,000 rows with a new status value `'H'` were inserted, so the histogram has no step for `'H'` and the statistic is never auto-updated.
  - B – the same after `UPDATE STATISTICS … WITH FULLSCAN`.
  - Workload: `WHERE order_status = 'H' OPTION (RECOMPILE)`, 1M of 6M rows. Cold and warm cache.
- **Result:**

| Metric | A – stale statistics | B – updated statistics | Change |
|---|---|---|---|
| Estimated rows | 1 | 1,000,000 | – |
| Actual rows | 1,000,000 | 1,000,000 | – |
| Plan | Index Seek + Key Lookup (nested loops) | Clustered Index Scan (parallel) | – |
| Duration, warm, ms | 1,850 (1,814–1,853) | 238 (232–284) | 7.8× faster |
| Duration, cold, ms | 2,509 (2,506–2,554) | 670 (644–724) | 3.7× faster |
| CPU, warm, ms | 1,849 | 841 | 2.2× less |
| Logical reads | 3,001,403 | 101,014 | 30× fewer |
| UPDATE STATISTICS duration, s | – | 1.97 | – |

- **Decision rule:**
  - Refresh statistics explicitly after bulk loads and after data changes that add new values or shift the distribution.
  - The auto-update threshold may not trigger in time, and it can be switched off per statistic.
- **Finding (#finding-4-1):** With stale statistics, SQL Server estimated 1 row for a value that matched 1,000,000 rows. It chose an index seek with 1,000,000 key lookups (3.0M logical reads) and ran 7.8× slower warm (1,850 ms vs 238 ms) and 3.7× slower cold. `UPDATE STATISTICS … WITH FULLSCAN` took 1.97 s and fixed the plan. Script: [case-4-1.sql](case-4-1.sql).
- **Spread notes:** warm B 21.8% (232–284 ms). The plan is parallel and includes compilation, and the spread follows worker scheduling.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
