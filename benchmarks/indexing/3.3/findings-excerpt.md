# Findings for case 3.3

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 3.3 – Does index fragmentation slow down singleton lookups?

- **Common belief:** "Fragmentation slows every query."
- **Conditions:**
  - A – fragmented `email` index (99.3% fragmentation, 69.0% density).
  - B – the same index after `REBUILD`.
  - Workload: equality lookup of one `email` value. Cold and warm cache.
- **Result:**

| Metric | A – fragmented | B – rebuilt | Change |
|---|---|---|---|
| Duration, warm, ms | 0.026 (0.024–0.050) | 0.027 (0.021–0.049) | within noise |
| Duration, cold, ms | 0.68 (0.63–0.86) | 1.08 (0.92–1.22) | within noise |
| Logical reads | 4 | 3 | −1 (one index level) |
| Index depth | 4 | 3 | −1 |

- **Plan:** Index Seek in both states.
- **Decision rule:**
  - Fragmentation does not affect single-row seeks.
  - If a workload is mostly point lookups, fragmentation alone is not a reason to rebuild.
- **Finding (#finding-3-3):** A singleton seek on an index with 99.3% fragmentation took 0.026 ms; after a rebuild it took 0.027 ms. The difference is within the run-to-run spread (0.021–0.050 ms across both states).
  - The seek read one page per index level: 4 pages on the fragmented index, which is one level deeper, and 3 after the rebuild.
  - With a cold cache, both states finished in about 1 ms. The rebuilt index was not faster.
  - Script: [case-3-3.sql](case-3-3.sql).
- **Spread notes:** 27–104% at absolute spreads of 26–296 µs. This is the control case, and its comparison metric is logical reads.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
