# Findings for case 6.2

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 6.2 – IDENTITY or GUID as a clustered key?

- **Common belief:** "The key type is a modeling choice, not a performance one."
- **Conditions:**
  - A – a table clustered on `int IDENTITY`.
  - B – the same table clustered on a random `uniqueidentifier`. Same columns and payload.
  - Workload: load 1,000,000 rows in batches of 1,000 (1,000 statements) into an empty table, 5 runs.
  - Duration is that of the whole load procedure call, from the monotonic 1 ms timer.
- **Result:**

| Metric | A – IDENTITY | B – random GUID | Change |
|---|---|---|---|
| Load duration, s | 5.08 (4.93–5.17) | 18.28 (18.06–18.36) | 3.6× longer |
| CPU, s | 4.79 | 17.87 | 3.7× |
| Log volume, MB | 246.3 | 388.0 | 1.58× |
| Leaf page allocations | 16,394 | 25,936 | 1.58× |
| Fragmentation after load, % | 0.4 | 99.2 | – |
| Page density after load, % | 99.5 | 69.0 | – |
| Table size, MB | 128.1 | 202.6 | 1.58× |

- **Decision rule:**
  - Use an ever-increasing clustered key for insert-heavy tables.
  - If a GUID is required, generate it sequentially (`NEWSEQUENTIALID()` or a time-ordered UUID in the application), or keep it as a nonclustered key.
- **Finding (#finding-6-2):** Loading 1M rows into a table clustered on a random GUID took 3.6× longer (18.3 s vs 5.1 s).
  - It produced 1.58× more leaf page allocations (25,936 vs 16,394) and 1.58× more log.
  - It ended at 99.2% fragmentation and 69% page density, against 0.4% and 99.5% with IDENTITY.
  - The table was 58% larger for the same rows.
  - Script: [case-6-2.sql](case-6-2.sql).
- **Spread notes:** within 5%.
- **Note:** an `EXEC` parameter cannot be an expression (`@value = @alloc1 - @alloc0` does not compile), so the case stores the difference in a variable first.
- **Plans:** not captured; the workload is 1,000 statements per run.
