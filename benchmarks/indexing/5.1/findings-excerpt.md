# Findings for case 5.1

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 5.1 – Can statistics-only maintenance replace index rebuilds?

- **Common belief:** "Without regular rebuilds, performance decays."
- **Conditions:** A – N (no maintenance). B – S (`UPDATE STATISTICS` on the table after every cycle, no rebuilds).
- **Result:**

| Metric | A – no maintenance | B – statistics only | Change | S vs rebuild all (R) |
|---|---|---|---|---|
| Total maintenance time, s | 0 | 4.1 (4.0–4.2) | – | 6% of R |
| Total maintenance log, MB | 0 | 1.1 | – | 0.01% of R |
| Range query, cold, ms | 7.73 | 8.11 | +4.0% (−0.5…+11.4) | R is 14.4% faster |
| Customer lookup, cold, ms | 1.017 | 1.190 | +15.1% (−14.2…+22.0) | R is 36.2% faster |
| Aggregate, cold, ms | 639.0 | 668.8 | +7.2% (−7.3…+11.7) | R is 23.9% faster |

- **Decision rule:**
  - Statistics maintenance fixes estimates (Case 4.1). It does not fix pages: it cannot recover the space lost to splits and deletes.
  - If query performance is limited by low page density, as in this test, index maintenance helps and statistics maintenance alone does not.
  - Start with statistics maintenance where plans depend on new values, and add index maintenance for indexes whose density drops.
- **Finding (#finding-5-1):** Statistics-only maintenance took 4.1 s in total, 6% of a full rebuild, but did not keep query time near the rebuild-all strategy.
  - The queries were 20–50% slower than with rebuild-all (8.11 vs 6.76 ms, 1.190 vs 0.792 ms, 668.8 vs 516.0 ms).
  - They were also no faster than with no maintenance at all: +4% to +15% in the median over passes.
  - In this workload the plans were already right. The cost came from the nonclustered indexes at 51% page density, which only a rebuild or reorganize recovers.
  - Script: [case-5-run-strategy.sql](case-5-run-strategy.sql).
