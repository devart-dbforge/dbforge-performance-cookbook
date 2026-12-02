# Findings for case 2.2

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 2.2 – How much do exact duplicate indexes cost?

- **Common belief:** "SQL Server doesn't allow two identical indexes."
- **Conditions:** `person.big_person`, 2M rows.
  - A – two identical indexes on `last_name`. Both were created without a warning, and the duplicate-index query in the case found them.
  - B – one index on `last_name`.
  - Workload: `DELETE` of 100,000 rows by `person_id` range; the rows are restored outside the measured window. Warm cache, 5 runs.
- **Result:**

| Metric | A – exact duplicate | B – single index | Change |
|---|---|---|---|
| DELETE duration, ms | 1,261.0 (1,222.3–1,298.3) | 655.6 (617.8–711.5) | −48% |
| CPU, ms | 1,260.5 | 655.3 | −48% |
| Logical reads | 880,993 | 358,340 | −59% |
| Log volume, MB | 51.4 | 41.3 | −20% |
| Index space, MB | 98.4 | 49.2 | −49.2 |

- **Plans:**
  - A – a wide plan (Sequence: Clustered Index Delete, then a Sort → Table Spool → Index Delete per nonclustered index).
  - B – one Index Delete after a Sort.
- **Decision rule:**
  - An exact duplicate generally provides no additional read benefit. 
  - Check for dependencies, such as index hints or forced plans, before dropping it.
- **Finding (#finding-2-2):** SQL Server accepted two identical indexes on `last_name` without a warning. The duplicate added 49.2 MB of space and made a 100,000-row DELETE 92% slower (1,261 ms vs 656 ms) with 25% more log (51.4 MB vs 41.3 MB). Script: [case-2-2.sql](case-2-2.sql).
- **Spread notes:** within 14.3%.
- **Plans:** [A-main-1.sqlplan](plans/A-main-1.sqlplan), [B-main-1.sqlplan](plans/B-main-1.sqlplan).
