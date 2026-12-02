# Findings for case 3.2

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 3.2 – Fragmentation or page density: which one should you monitor?

- **Common belief:** "Low fragmentation means a healthy index."
- **Conditions:**
  - A – the `email` index at 0.0% fragmentation but 50.0% page density: rebuilt, then every second row deleted and ghost records cleaned up.
  - B – the same index rebuilt after the delete (0.0%, 99.6%).
  - Workloads:
    - range scan `email >= 'A0' AND email < 'A8'` (31,334 rows after the delete), cold and warm;
    - full index scan, cold.
- **Result:**

| Metric | A – 50% density | B – 100% density | Change |
|---|---|---|---|
| Fragmentation, % | 0.0 | 0.0 | – |
| Range scan, cold, ms | 9.15 (8.80–9.53) | 7.74 (7.54–8.20) | +18% |
| Range scan, warm, ms | 5.98 (5.91–6.15) | 5.26 (5.25–5.74) | +14% |
| Range scan logical reads | 455 | 231 | 1.97× |
| Buffer pool pages after the range scan | 473 | 249 | 1.90× |
| Full scan, cold, ms | 168.8 (166.6–174.1) | 123.4 (115.4–127.0) | +37% |
| Full scan logical reads | 14,503 | 7,254 | 2.00× |
| Index pages | 14,390 | 7,196 | 2.00× |

- **Decision rule:**
  - Include `avg_page_space_used_in_percent` in monitoring. Fragmentation thresholds alone miss indexes that are in order but half empty.
  - Do not expect a rebuild for density alone to give the large cold-cache gains of Case 3.1. Those come from fragmentation.
- **Finding (#finding-3-2):** An index that fragmentation reports as healthy (0.0%) but at 50% page density needed 1.97× more logical reads for the same range scan and ran 14% slower warm and 18% slower cold than after a rebuild. A full scan read twice the pages and was 37% slower. Script: [case-3-2.sql](case-3-2.sql).
- **Spread notes:** within 9.5%.
- **Plans:** [A-range-1](plans/A-range-1.sqlplan), [B-range-1](plans/B-range-1.sqlplan), [A-full-1](plans/A-full-1.sqlplan), [B-full-1](plans/B-full-1.sqlplan).
