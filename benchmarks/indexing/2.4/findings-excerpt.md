# Findings for case 2.4

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 2.4 – Should you drop a left-prefix duplicate index?

- **Common belief:** "The narrower index is faster for reads, so keep both."
- **Conditions:** `sales.big_orders`.
  - A – two indexes, `ix_d1 (order_date)` and `ix_d2 (order_date, order_status)`.
  - B – only `ix_d2`, rebuilt before the B runs so that it starts in the same physical state as in A (see the deviation below).
  - Workloads:
    - read: one-week range on `order_date`, 31,875 rows, cold and warm, 5 runs;
    - write: `INSERT` of 100,000 rows, warm, 11 runs.
- **Result:**

| Metric | A – prefix duplicate | B – composite only | Change |
|---|---|---|---|
| Read duration, warm, ms | 5.40 (5.34–5.48) | 5.39 (5.33–5.90) | −0.3% |
| Read duration, cold, ms | 7.00 (6.81–7.20) | 6.95 (6.67–7.39) | −0.8% |
| Read logical reads | 68 | 71 | +4.4% |
| INSERT duration, ms | 1,191.0 (1,106.0–1,527.9) | 637.9 (614.3–725.4) | −46% |
| INSERT log, MB | 44.3 | 34.1 | −23% |
| Index space, MB | 159.3 | 82.1 | −77.2 |

- **Plans:** both read queries use an Index Seek: on `ix_d1` in A and `ix_d2` in B.
- **Decision rule:**
  - Drop the left-prefix index when the wider index serves the same seeks and the read difference stays within run-to-run noise.
  - Keep it only if the wider index is much larger and the narrow one serves very frequent scans.
- **Finding (#finding-2-4):** Removing the `(order_date)` index that duplicated the prefix of `(order_date, order_status)` changed read time by less than 1% and logical reads by 3 pages (68 → 71). The INSERT of 100,000 rows became 46% faster (1,191 ms → 638 ms) with 23% less log, and 77.2 MB of space was freed. Script: [case-2-4.sql](case-2-4.sql).
- **Spread notes:**
  - INSERT A 35.4% over 11 runs: six runs at 1,106–1,191 ms, four at 1,426–1,528 ms (bimodal).
  - INSERT B 17.4%: one of the 11 runs took 725 ms.
- **Procedure note:**
  - Without a rebuild, B would read `ix_d2` right after the A writes.
  - Those writes insert 100,000 rows into the middle of `ix_d2` and delete them again. This leaves it 98% fragmented at 50% page density, with twice the pages.
  - Before the rebuild, B required 138 logical reads, compared with 68 after the rebuild. The cause was the procedure, not the wider key.
  - The case now rebuilds `ix_d2` after dropping `ix_d1`.
  - The write runs are not affected. In both states the untimed first run splits the pages, and the timed runs insert the same keys into the freed space.
- **Plans:** [A-read-1.sqlplan](plans/A-read-1.sqlplan), [B-read-1.sqlplan](plans/B-read-1.sqlplan).
