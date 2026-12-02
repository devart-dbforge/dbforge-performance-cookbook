# Findings for case 3.1

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 3.1 – How much does fragmentation slow down range scans?

- **Common belief:** "Above 30% fragmentation, range scans degrade sharply."
- **Conditions:**
  - A – fragmented `email` index (99.3%, 69.0% density).
  - B – the same index after `REBUILD`.
  - Workload: range scan `email >= 'A0' AND email < 'A8'`, 62,279 rows (3%). Cold and warm cache.
- **Result:**

| Metric | A – fragmented | B – rebuilt | Change |
|---|---|---|---|
| Duration, cold, ms | 42.8 (40.6–52.4) | 13.7 (13.3–14.0) | 3.1× slower (+213%) |
| Duration, warm, ms | 12.3 (11.5–12.7) | 10.6 (10.5–11.1) | +16% |
| Logical reads | 646 | 455 | 1.42× |
| Physical reads, cold | 4,468 | 473 | 9.4× |
| Index depth | 4 | 3 | – |

- **Plan:** Index Seek (range) in both states.
- **Decision rule:**
  - Rebuild for range-scan workloads when the cold-cache slowdown matters for your SLA.
  - In a warm cache, only the extra pages from lower density cost anything.
- **Finding (#finding-3-1):** A 3% range scan on an index with 99.3% fragmentation and 69% page density was 3.1× slower on a cold cache (42.8 ms vs 13.7 ms) and 16% slower on a warm cache than after a rebuild.
  - Logical reads grew 1.42× because the pages were 69% full. This matches the density ratio (99.6 / 69.0 = 1.44).
  - The cold penalty was much larger than the extra pages: the fragmented index incurred substantially more physical reads than logical reads (4,468 vs 646), while the rebuilt index needed almost as many physical as logical reads (473 vs 455). This suggests the extra I/O comes from read-ahead on out-of-order leaf pages. After the rebuild, 473 physical reads served 455 logical reads.
  - Script: [case-3-1.sql](case-3-1.sql).
- **Spread notes:** cold A 27.7%: one run at 52.4 ms; the other four were within 9.4%.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
