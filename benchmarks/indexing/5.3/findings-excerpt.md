# Findings for case 5.3

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 5.3 – Is a nightly rebuild of every index worth it?

- **Common belief:** "Rebuilding everything every night is the safe default."
- **Conditions:** A – N (no maintenance). B – R (rebuild all indexes after every cycle).
- **Result:**

| Metric | A – no maintenance | B – rebuild all | Change |
|---|---|---|---|
| Total maintenance time, s | 0 | 67.3 (65.8–68.3) | – |
| Total maintenance log, MB | 0 | 9,018 | – |
| Range query, cold, ms | 7.73 | 6.76 | −12.6% (−14.1…−9.3) |
| Customer lookup, cold, ms | 1.017 | 0.792 | −25.4% (−37.3…−2.0) |
| Aggregate, cold, ms | 639.0 | 516.0 | −18.4% (−24.7…−9.6) |

- **Decision rule:** a full nightly rebuild pays off only if the query gain over no maintenance justifies its total time and log. The log also lands in log backups and replicas.
- **Finding (#finding-5-3):** Over 10 change cycles, rebuilding every index after each cycle cost 67.3 s and 9.0 GB of log. It made the three queries 18.8% faster on average than doing nothing: 12.6% for the range query, 25.4% for the customer lookup and 18.4% for the aggregate.
  - The gain came from the nonclustered indexes. Without maintenance, the nonclustered indexes reached 96% fragmentation and 51% page density, nearly doubling in size. 
  - The clustered index stayed at 0% fragmentation in every strategy.
  - Script: [case-5-run-strategy.sql](case-5-run-strategy.sql).
