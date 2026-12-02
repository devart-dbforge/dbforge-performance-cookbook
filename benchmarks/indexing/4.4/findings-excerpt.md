# Findings for case 4.4

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 4.4 – Is REBUILD worth its cost?

- **Common belief:** "Rebuild is the thorough option, so it is always better."
- **Conditions:**
  - A – the same fragmented `email` index.
  - B – the same index after `ALTER INDEX … REBUILD`.
  - Workloads:
    - effect: the range scan from Case 4.3;
    - cost: the REBUILD itself.
- **Result:**

| Metric | A – fragmented | B – after REBUILD | Change |
|---|---|---|---|
| Fragmentation / density, % | 99.3 / 69.0 | 0.0 / 99.6 | – |
| Leaf pages / depth | 20,666 / 4 | 14,391 / 3 | −30% / −1 |
| Range scan, cold, ms | 40.5 (39.0–46.6) | 14.4 (13.6–15.5) | 2.8× faster |
| Range scan, warm, ms | 11.46 (11.16–11.83) | 11.71 (10.80–12.10) | +2% (no difference) |
| Range scan logical reads | 646 | 455 | −30% |
| REBUILD duration, s | – | 0.967 (0.919–1.053) | vs REORGANIZE: 13× faster |
| REBUILD CPU, s | – | 2.48 (parallel plan) | – |
| REBUILD log, MB | – | 122.0 | vs REORGANIZE: 3.6× less |

- **Decision rule:**
  - REBUILD is preferable to REORGANIZE when its query performance benefits justify the maintenance time and transaction log volume.
  - On heavily fragmented indexes it is often both faster and cheaper.
  - Offline REBUILD blocks access to the index for its duration. Concurrency effects are out of scope of this edition.
- **Finding (#finding-4-4):** On the same fragmented index, REBUILD took 0.97 s and 122 MB of log, against 12.7 s and 437 MB for REORGANIZE. That is 13× faster with 3.6× less log. The cold range scan also took 21% less time after REBUILD than after REORGANIZE (14.4 ms vs 18.1 ms; 473 vs 545 physical reads), with an index one level shallower. Script: [case-4-4.sql](case-4-4.sql).
- **Spread notes:** cold A 18.8%: one run at 46.6 ms, the others within 6.7%.
- **Plans:** [A-range-1.sqlplan](plans/A-range-1.sqlplan), [B-range-1.sqlplan](plans/B-range-1.sqlplan).
