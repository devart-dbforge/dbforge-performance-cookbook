# Findings for case 3.4

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 3.4 – Does fragmentation matter on a cold-cache full scan?

- **Common belief:** "On SSD, fragmentation doesn't matter anymore."
- **Conditions:**
  - A – fragmented `email` index.
  - B – the same index after `REBUILD`.
  - Workload: full scan of the index (`COUNT_BIG(*)` with an index hint, 2,000,000 rows). Cold cache only.
- **Result:**

| Metric | A – fragmented | B – rebuilt | Change |
|---|---|---|---|
| Duration, cold, ms | 340.5 (331.2–343.7) | 242.9 (237.1–249.3) | 1.40× |
| Logical reads | 20,921 | 14,503 | 1.44× |
| Physical reads, cold | 21,046 | 14,518 | 1.45× |
| Pages in the index | 20,666 | 14,390 | 1.44× |

- **Plan:** Stream Aggregate over an Index Scan in both states.
- **Decision rule:**
  - On SSD, the cost of fragmentation on full scans comes from extra pages, not from out-of-order reads.
  - Monitor page count and density for scan-heavy indexes.
- **Finding (#finding-3-4):** On virtual SSD storage, a cold full scan of the fragmented index took 340.5 ms against 242.9 ms after a rebuild (+40%).
  - The page count grew by 44%, which largely explains the difference: time per page read was the same in both states (16.3 µs vs 16.7 µs).
  - Unlike the range scan in Case 3.1, the full scan read almost exactly the pages it needed (21,046 physical for 20,921 logical). Out-of-order pages added no measurable cost.
  - Script: [case-3-4.sql](case-3-4.sql).
- **Spread notes:** within 5%.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
