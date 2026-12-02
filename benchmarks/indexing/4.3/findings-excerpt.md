# Findings for case 4.3

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 4.3 – What does REORGANIZE actually give you?

- **Common belief:** "REORGANIZE is a cheap rebuild."
- **Conditions:**
  - A – the fragmented `email` index on `person.big_person_frag` (2M rows; 99.3% fragmentation, 69.0% density).
  - B – the same index after `ALTER INDEX … REORGANIZE`.
  - Workloads:
    - effect: range scan `email >= 'A0' AND email < 'A8'` (62,279 rows), cold and warm;
    - cost: the REORGANIZE itself.
- **Result:**

| Metric | A – fragmented | B – after REORGANIZE | Change |
|---|---|---|---|
| Fragmentation / density, % | 99.3 / 69.0 | 1.1 / 99.5 | – |
| Leaf pages / depth | 20,666 / 4 | 14,525 / 4 | −30% / same |
| Range scan, cold, ms | 48.2 (43.5–50.0) | 18.1 (16.7–20.9) | 2.7× faster |
| Range scan, warm, ms | 11.36 (11.06–11.87) | 11.24 (10.76–12.61) | −1% (no difference) |
| Range scan logical reads | 646 | 465 | −28% |
| REORGANIZE duration, s | – | 12.70 (12.34–13.60) | – |
| REORGANIZE CPU, s | – | 8.37 | – |
| REORGANIZE log, MB | – | 437.4 | – |

- **Decision rule:**
  - Use REORGANIZE when you need an online, interruptible operation and the index is only moderately fragmented.
  - Before making it the default, compare its time and log volume with REBUILD (Case 4.4).
- **Finding (#finding-4-3):** REORGANIZE took the index from 99.3% fragmentation and 69% density to 1.1% and 99.5%, and made the cold range scan 2.7× faster (48.2 ms → 18.1 ms). The warm range scan did not change measurably. On a 2M-row index the operation took 12.7 s and wrote 437 MB of log. Unlike REBUILD, it compacted the leaf level but left the index one level deeper (4 levels). Script: [case-4-3.sql](case-4-3.sql).
- **Spread notes:**
  - Cold B 23.1%: cold reads.
  - Warm B 16.5%: one slow first run.
- **Plans:** [A-range-1.sqlplan](plans/A-range-1.sqlplan), [B-range-1.sqlplan](plans/B-range-1.sqlplan).
