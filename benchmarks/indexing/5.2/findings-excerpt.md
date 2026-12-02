# Findings for case 5.2

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 5.2 – How much maintenance time do thresholds save over rebuilding everything?

- **Common belief:** "Threshold-based maintenance trades query speed for a shorter window."
- **Conditions:** A – R (rebuild all, Case 5.3 B). B – T (thresholds, Case 5.4 B). Results are reused from those cases.
- **Result:**

| Metric | A – rebuild all | B – thresholds | Change |
|---|---|---|---|
| Total maintenance time, s | 67.3 | 22.7 | −66% |
| Total maintenance log, MB | 9,018 | 2,027 | −78% |
| Range query, cold, ms | 6.76 | 6.84 | +0.7% (−4.1…+5.2) |
| Customer lookup, cold, ms | 0.792 | 0.804 | +1.1% (−1.3…+34.5) |
| Aggregate, cold, ms | 516.0 | 516.6 | +0.1% (−6.7…+2.8) |
| Wasted maintenance, % | 9.7 (0–19.5) | 0.0 (0–9.9) | – |

- **Wasted maintenance** is the share of maintenance time spent on cycles whose per-cycle query gain was under 5%. The 5% threshold is inside the noise of the 7 ms per-cycle probe. Treat this metric as indicative; across passes it ranged from 0 to 19.5% for R.
- **Decision rule:** prefer the strategy with the lowest maintenance time and log among those whose query time is within run-to-run noise of the best.
- **Finding (#finding-5-2):** Threshold-based maintenance used 34% of the time and 22% of the log of a full rebuild, with query execution times differing by about 1% or less (median over 5 passes).
  - The difference, 44.6 s of the 67.3 s (about two thirds of the rebuild-all time), corresponds to the clustered-index rebuild that rebuild-all performs every cycle and the threshold strategy skips.
  - That index never exceeded 5% fragmentation, and rebuilding it gave no measurable query gain.
  - Script: [case-5-run-strategy.sql](case-5-run-strategy.sql).
