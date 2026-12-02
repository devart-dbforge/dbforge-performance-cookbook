# Findings for case 6.3

This document provides detailed results for the case: conditions, a results table with min–max ranges, plans and spread notes.

## Case 6.3 – When does a filtered index beat a full index?

- **Common belief:** "A filtered index is always faster to read."
- **Conditions:** `sales.big_orders`.
  - A – index on `order_status` INCLUDE (`order_date`) over all rows.
  - B – the same index filtered by `WHERE order_status = 'X'` (1% of rows).
  - Workloads:
    - read: `WHERE order_status = 'X'` with a literal (50,000 rows), cold and warm;
    - write: `INSERT` of 100,000 rows, 1% of which with status `'X'`, warm.
- **Result:**

| Metric | A – full index | B – filtered index | Change |
|---|---|---|---|
| Read duration, warm, ms | 7.87 (7.60–8.57) | 7.68 (7.61–8.05) | −2.5% |
| Read duration, cold, ms | 9.62 (9.47–9.87) | 9.11 (8.73–9.22) | −5.3% |
| Read logical reads | 111 | 108 | −2.7% |
| INSERT duration, ms | 536.4 (515.9–557.6) | 313.3 (294.5–321.6) | −42% |
| INSERT log, MB | 34.4 | 24.0 | −30% |
| Index size, MB | 82.1 | 0.83 | 99× smaller |

- **Plans:** both reads are an Index Seek on `ix_status`, so the filtered index was used in B.
- **Parameter pitfall:** checked with the actual plans in state B, and in four query forms:

| Query form | Filtered index used? |
|---|---|
| Literal `WHERE order_status = 'X'` | Yes – Index Seek |
| Local variable `WHERE order_status = @s` | No – Clustered Index Scan with an `UnmatchedIndexes` warning |
| Variable + `OPTION (RECOMPILE)`, query returns a result set | Yes – Index Seek |
| Variable + `OPTION (RECOMPILE)`, query assigns to variables (`SELECT @id = …`) | **No** – Clustered Index Scan with `UnmatchedIndexes`, although the plan was compiled for `'X'` |

- **Decision rule:**
  - A filtered index pays off on size and write cost when queries target a small, stable subset. Read performance improves only slightly compared with a full covering index.
  - Queries must use a literal for the filtered value, or `OPTION (RECOMPILE)` in a statement that returns rows. With a parameter or variable, the filtered index is not used.
  - Check the actual plan for the `UnmatchedIndexes` warning.
- **Finding (#finding-6-3):** A filtered index on the 1% `'X'` status was 99× smaller than a full index (0.83 MB vs 82.1 MB) and made INSERT 42% cheaper with 30% less log. Warm-cache read duration changed by only 2.5% (7.87 ms vs 7.68 ms), with almost the same logical read count (108 vs 111).
  - With a variable instead of the literal, the filtered index was not used.
  - `OPTION (RECOMPILE)` fixed that only for a statement that returns a result set, not for one that assigns to variables.
  - Script: [case-6-3.sql](case-6-3.sql).
- **Spread notes:** within 12.3%.
- **Plans:** [A-read-1](plans/A-read-1.sqlplan), [B-read-1](plans/B-read-1.sqlplan), [A-write-1](plans/A-write-1.sqlplan), [B-write-1](plans/B-write-1.sqlplan).
  - Variable form: [B-param-2](plans/B-param-2.sqlplan).
  - Variable + RECOMPILE with assignment: [B-param-recompile-2](plans/B-param-recompile-2.sqlplan).
  - The `-1` files for these two workloads are internal statements recorded during the execution plan capture in the same session, rather than the query.
