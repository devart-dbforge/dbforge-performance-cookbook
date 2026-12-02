# Findings for case 5.4

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 5.4 – Do the classic 5% / 30% thresholds pay off?

- **Common belief:** "Reorganize above 5%, rebuild above 30% – a universal rule."
- **Conditions:** A – N (no maintenance). B – T (the threshold strategy above).
- **Result:**

| Metric | A – no maintenance | B – 5/30% thresholds | Change |
|---|---|---|---|
| Total maintenance time, s | 0 | 22.7 (22.3–23.3) | – |
| Total maintenance log, MB | 0 | 2,027 | – |
| Rebuilds / reorganizes | – | 20 / 0 (in every pass) | – |
| Range query, cold, ms | 7.73 | 6.84 | −13.0% (−14.2…−5.5) |
| Customer lookup, cold, ms | 1.017 | 0.804 | −24.3% (−37.0…+4.7) |
| Aggregate, cold, ms | 639.0 | 516.6 | −18.7% (−22.5…−15.6) |

- **Decision rule:**
  - Thresholds are a starting point. Validate them against measured query gains on your own workload, and include page density in the decision.
- **Finding (#finding-5-4):** The 5/30% rule triggered 20 rebuilds and 0 reorganizes over 10 cycles, in every pass.
  - One cycle of this churn takes both nonclustered indexes past 30% fragmentation, so the 5–30% REORGANIZE band was never used.
  - The clustered index stayed below 5% and was never touched.
  - The rule cost 22.7 s of maintenance and 2.0 GB of log and improved query time by 13–24% compared with no maintenance.
  - Script: [case-5-run-strategy.sql](case-5-run-strategy.sql).
