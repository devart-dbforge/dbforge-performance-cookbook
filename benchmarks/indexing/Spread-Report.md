# Spread report

This report covers the 19 variants with run-to-run spread above 15% across 41 A/B comparisons.
Data: each case folder holds its aggregate comparison data (`results-compare_ab.csv`, `results-index_state.csv`), for example [1.1](1.1/) and [2.4](2.4/). Group 5 is summarized separately: [5.1/group5-passes-report.txt](5.1/group5-passes-report.txt).

## Rules

- **Spread** = (max − min) / median of the timed runs of one variant, in %.
- **Gate 2** (the gate rules of the benchmark):
  - `REPEAT` if the relative spread exceeds 20% **and** its absolute spread exceeds 0.5 ms.;
  - `EXPLAIN` if the relative spread exceeds 15%;
  - `ok` otherwise.
- The 0.5 ms threshold is part of the benchmark protocol. Below it a spread in % only reflects scheduler jitter: 3.3 warm runs in 21–50 µs. 
- For very short queries, the report emphasizes logical reads.
- **What "repeat" means here:**
  - The benchmark ran twice on the same host. The second full pass is the basis of the final dataset.
  - Case 2.1 uses a later run with 11 timed executions per variant.
  - Case 2.4 uses a later run with 11 timed INSERT executions per variant, after the script was updated to rebuild the composite index before variant B. Its B reads had run on an index split by the A writes (see the note in [2.4/case-2-4.sql](2.4/case-2-4.sql)). The published 2.4 values come from that run.
  - A spread that reappears in an independent pass is a property of the measurement and is explained below. Repeating it a third time would not remove it.
  - Group 5 aggregates five passes, starting with the second full pass and adding four Group 5 passes.
- **Published value:** We report the median and the full min–max range. The median reduces the influence of a single slow run.

## Summary

- 41 A/B comparisons; 19 variants are above 15 %.
- **Results identical:** A and B return the same result (gate 1) in every case.
- **Conclusions unaffected:** the larger effects had the same direction in both datasets. For the warm range scan in Case 4.4, the A/B ratio moved from 1.10× to 0.98×. The case treats this small warm-cache difference as inconclusive.
  - The published A/B duration ratio was within ±10% of the first-pass ratio in 34 of 41 comparisons.
  - The seven outside that range: 1.1 cold (61.7× → 53.3×), 1.2 cold (39.2× → 34.9×), 1.3 cold (73.9× → 65.1×), 3.2 warm (1.0× → 1.1×), 3.3 cold (0.77 → 0.63, sub-millisecond), 4.4 warm (1.10 → 0.98, both "no difference"), 6.1 read warm (15.4× → 13.0×).
- **Observed patterns and possible causes:**

| Cause | Variants | Pattern |
|---|---|---|
| **T1. Timing of short queries** | 1.4 prefix B, 1.2 warm B, 3.3 A/B | Absolute spread 24–296 µs; logical reads are constant |
| **T2. Cold reads from the virtual disk** | 1.1 cold B, 1.2 cold B, 4.3 cold B, 6.1 read cold B | In the listed variants, the physical-read count was stable after the first cold run. Duration still varied by 1–4 ms across runs |
| **T3. One slow run** | 2.4 write B, 3.1 cold A, 4.1 warm B, 4.4 cold A, 4.3 warm B, 6.4 warm B | One run is 12–45 % above the median; the others are within 6.5–17.6 %. Not reproduced in the other pass, except 4.1 |
| **T4. Bimodal INSERT** | 2.1 B, 2.4 write A | Identical work by every counter, two clusters of durations ~30–45 % apart |

## All variants above 15 %

Times in ms. "W/o max" = The range after dropping the slowest run, divided by the original median of all timed runs.

| Case | Workload | Cache | Var | Runs | Median | Min–max | Spread | Abs. | W/o max | Gate | Cause | Pass 1 spread | Action |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1.1 | main | cold | B | 5 | 9.479 | 8.053–10.243 | 23.1 % | 2.19 | 15.3 % | REPEAT | T2 | 18.2 % | Repeated (2 passes, plus 3 smoke passes: 26–34 %); reads as primary metric |
| 1.2 | main | cold | B | 5 | 16.669 | 15.750–18.264 | 15.1 % | 2.51 | 11.9 % | EXPLAIN | T2 | 39.6 % | Explained |
| 1.2 | main | warm | B | 5 | 0.476 | 0.452–0.525 | 15.3 % | 0.073 | 6.9 % | EXPLAIN | T1 | 37.5 % | Explained |
| 1.4 | prefix | cold | B | 5 | 1.050 | 0.969–1.176 | 19.7 % | 0.21 | 9.3 % | EXPLAIN | T1 | 47.1 % | Reads as primary metric |
| 1.4 | prefix | warm | B | 5 | 0.030 | 0.028–0.052 | 80.0 % | 0.024 | 16.7 % | EXPLAIN | T1 | 66.7 % | Reads as primary metric |
| 2.1 | main | warm | B | 11 | 4,941.9 | 4,453.5–5,919.8 | 29.7 % | 1,466 | 17.9 % | REPEAT | T4 | 25.4 % | 11 runs; 4 independent invocations compared |
| 2.4 | write | warm | A | 11 | 1,191.0 | 1,106.0–1,527.9 | 35.4 % | 422 | 34.2 % | REPEAT | T4 | 32.2 % | 11 runs; 3 invocations compared |
| 2.4 | write | warm | B | 11 | 637.9 | 614.3–725.4 | 17.4 % | 111 | 11.1 % | EXPLAIN | T3 | 14.2 % | Explained |
| 3.1 | main | cold | A | 5 | 42.782 | 40.579–52.432 | 27.7 % | 11.85 | 9.4 % | REPEAT | T3 | 6.1 % | Reviewed against pass 1. The high spread occurred only in the published pass. |
| 3.3 | main | cold | A | 5 | 0.681 | 0.628–0.863 | 34.5 % | 0.24 | 14.5 % | EXPLAIN | T1 | 40.5 % | Reads as primary metric |
| 3.3 | main | cold | B | 5 | 1.083 | 0.920–1.216 | 27.3 % | 0.30 | 21.9 % | EXPLAIN | T1 | 29.6 % | Reads as primary metric |
| 3.3 | main | warm | A | 5 | 0.026 | 0.024–0.050 | 100.0 % | 0.026 | 11.5 % | EXPLAIN | T1 | 92.6 % | Reads as primary metric |
| 3.3 | main | warm | B | 5 | 0.027 | 0.021–0.049 | 103.7 % | 0.028 | 22.2 % | EXPLAIN | T1 | 96.4 % | Reads as primary metric |
| 4.1 | main | warm | B | 5 | 238 | 232–284 | 21.8 % | 52 | 17.6 % | REPEAT | T3 | 22.4 % | Repeated; explained |
| 4.3 | range | cold | B | 5 | 18.138 | 16.691–20.878 | 23.1 % | 4.19 | 13.2 % | REPEAT | T2 | 21.2 % | Repeated; explained |
| 4.3 | range | warm | B | 5 | 11.236 | 10.757–12.612 | 16.5 % | 1.86 | 6.5 % | EXPLAIN | T3 | 4.9 % | Explained |
| 4.4 | range | cold | A | 5 | 40.482 | 38.999–46.603 | 18.8 % | 7.60 | 6.7 % | EXPLAIN | T3 | 1.7 % | Explained |
| 6.1 | read | cold | B | 5 | 2.315 | 2.235–3.057 | 35.5 % | 0.82 | 7.3 % | REPEAT | T2 | 20.5 % | Repeated; explained |
| 6.4 | main | warm | B | 5 | 8.375 | 7.640–12.158 | 53.9 % | 4.52 | 10.7 % | REPEAT | T3 | 12.5 % | Reviewed against pass 1. The high spread occurred only in the published pass. |

The A/B result (median duration of A divided by median duration of B) of every case above, in both passes:

| Case | Workload / cache | A/B ratio, pass 1 | A/B ratio, published | Median logical reads A / B for the listed cache state |
|---|---|---|---|---|
| 1.1 | cold | 61.7× | 53.3× | 48,331 / 885 |
| 1.4 | prefix warm | 8,208× | 8,182× | 34,541 / 3 |
| 1.4 | prefix cold | 412.15× | 393.42× | 34,541 / 3 |
| 1.2 | cold | 39.2× | 34.9× | 84,004 / 1,039 |
| 1.2 | warm | 770× | 710× | 84,004 / 321 |
| 2.1 | INSERT | B 17.7× slower | B 16.8× slower | 49,806 / 3,283,972 |
| 2.4 | write | 2.06× | 1.87× (2.00× in the run before the case fix) | 915,574 / 381,120 |
| 3.3 | warm | 0.96× | 0.96× | 4 / 3 |
| 3.3 | main cold | 0.768× | 0.629× | 4 / 3 |
| 3.1 | cold | 3.16× | 3.13× | 646 / 455 |
| 4.3 | cold | 2.56× | 2.66× | 646 / 465 |
| 4.3 | range warm | 1.073× | 1.011× | 646 / 465 |
| 4.4 | cold | 2.90× | 2.81× | 646 / 455 |
| 4.1 | warm | 7.29× | 7.77× | 3,001,403 / 101,014 |
| 6.1 | read cold | 14.1× | 13.1× | 33,586 / 19 |
| 6.4 | warm | 18.9× | 18.9× | 84,004 / 4,021 |

## Causes

### T1. Timing of short queries

- Durations are taken from `sys.dm_exec_query_stats` in microseconds, so the timer itself is precise.
- What varies is the execution:
  - a 26 µs query that is descheduled once takes 50 µs;
  - a 1 ms cold query depends on when its 16–24 physical reads complete.
- The logical reads are the same in every run, so they are the comparison metric for these variants:
  - 1.4 prefix: 34,541 against 3;
  - 1.2: 84,004 against 321;
  - 3.3: 4 against 3.
- For 3.3 the timing difference between A and B is smaller than the noise. That is the finding of the case and is not an artefact.

### T2. Cold reads from the virtual disk

- In cold runs every run reads the same pages from disk:
  - 1.1 B: 896 physical reads in runs 2–5;
  - 4.3 B: 545;
  - 6.1 B: 32.
- The time to read them varies by 1–4 ms, and duration and CPU time vary together.
- The host is a Xen VM, and the disk is virtual. Random-read latency on it is not constant at this scale.
- The noise is reproducible:
  - 1.1 cold B was 18–34 % in five passes (three smoke passes and two full passes);
  - 4.3 cold B was 21–23 % in both passes.
- It does not change the result: 1.1 cold B is 53–62× faster than A in both passes.
- **The first cold run** of a variant also reads 40–100 more logical pages than the others (1.1 B 926 against 885; 3.3 A 62 against 4). These are metadata and statistics pages, which are not yet in cache after the baseline restore or the index change. The median excludes this effect.

### T3. One slow run

- In these variants a single run is 12–45 % slower than the median. Its reads match the other runs, and its CPU time rises with its duration. The other runs are within 6.5–17.6 %.
- **2.4 write B:** one run of 11 took 725 ms, against 614–685 ms for the rest. Pass 1 had 14.2 %.
- **3.1 cold A, 4.4 cold A, 6.4 warm B:** the second run is the outlier. It did not happen in pass 1 (6.1 %, 1.7 %, 12.5 %).
- **4.1 warm B** (pass 1 22.4 %, published 21.8 %):
  - The query uses `OPTION (RECOMPILE)`, as the case requires. Duration therefore includes compilation and comes from the 1 ms monotonic timer (`timer_source = 'ticks'`).
  - The plan is parallel: CPU time is 828–960 ms against a duration of 232–284 ms.
  - The spread follows the scheduling of the parallel workers. The A/B result is 7.3–7.8× with a logical-reads ratio of 29.7×.

### T4. Bimodal INSERT

- **Affected workloads:** 100,000-row INSERTs into tables with several nonclustered indexes, in 2.1 B (10 extra indexes) and 2.4 write A (overlapping indexes).
- **The pattern is two clusters, not a smear.**
  - 2.4 write A: six runs at 1,106–1,191 ms, four at 1,426–1,528 ms and one in between (1,297 ms).
  - The same two clusters appeared on a second host (a laptop) at ~680 and ~930 ms.
- **The work is identical in fast and slow runs.** The 11 published runs of 2.4 write A read 915,574–915,578 logical pages. Ten diagnostic runs recorded the same values in every run for:
  - lock escalations: 13 attempts, 1 success;
  - auto-statistics updates: 0;
  - page allocations;
  - row and page locks;
  - lock waits: 0;
  - plan generation;
  - ghost records.
- **Causes ruled out:**
  - parallelism: the same spread at `MAXDOP 1`;
  - hypervisor steal time: 0.1 % on average;
  - host CPU frequency: all vCPUs at 2,993 MHz. A CPU-bound hash on the host varies by 2.4 %.
- What remains is the speed at which SQL Server on Linux executes the same work. We report this as observed and do not claim a cause.
- **How it is published:**
  - 11 runs instead of 5, median with min–max.
  - The same-variant medians of four independent invocations of 2.1 B during the day: 4,889 / 5,592 / 4,698 / 4,942 ms.
  - The A/B result is stable: 2.1 B is 16.8–17.7× slower than A in both passes. 2.4 write is 1.87–2.06× in three invocations; the median of A moves with the number of runs that fall into each cluster.
  - DELETE and UPDATE workloads (2.2 DELETE, 2.3 UPDATE, 6.1 write) and the smaller INSERT of 6.3 stay below 15 %.

## Group 5

- Group 5 measures small effects: maintenance changes query time by 0–25 %. Each query runs in about 1, 7 and 600 ms.
- **Within a pass** for N vs R in Case 5.3, median query time fell by 18.4% for q-agg, 12.6% for q-range, and 25.4% for q-customer. The changes vary by strategy and query.
- The cold per-cycle probe (30 runs per pass) is 10–94 %.
- **Group 5 was therefore run in 5 complete passes.** Each strategy started from its own restore. The published value is the median over the passes, with min–max ([5.1/group5-passes-report.txt](5.1/group5-passes-report.txt)).
- **Between passes:**

| Measure | Median [min–max] over 5 passes | Comment |
|---|---|---|
| Maintenance time R / S / T | 67.3 [65.8–68.3] / 4.1 [4.0–4.2] / 22.7 [22.3–23.3] s | Stable, spread 3.7–6.1 % |
| Maintenance log R / S / T | 9,018.2 [9,017.6–9,018.3] / 1.1 [1.0–1.1] / 2,027.2 [2,027.0–2,027.4] MB | Varied by less than 1 MB across the five passes for each strategy |
| T operations | 20 REBUILD, 0 REORGANIZE | Identical in every pass |
| 5.3 N→R, q-agg / q-range | −18.4 % [−24.7…−9.6] / −12.6 % [−14.1…−9.3] | Direction stable, size varies |
| 5.3 N→R, q-customer | −25.4 % [−37.3…−2.0] | ≈1 ms query; weakest evidence |
| 5.1 N→S, q-agg / q-range | +7.2 % [−7.3…+11.7] / +4.0 % [−0.5…+11.4] | S is at best equal to N, never clearly better |
| 5.2 R→T, q-agg / q-range | +0.1 % [−6.7…+2.8] / +0.7 % [−4.1…+5.2] | T = R within noise |
| Wasted maintenance R / S / T | 9.7 [0–19.5] / 80.7 [48.6–100] / 0.0 [0–9.9] % | The 5 % threshold sits inside the noise of the q-* medians; report as indicative only |

- **The first full pass** is excluded from Group 5. In that pass, maintenance and some queries were timed with `SYSDATETIME()`, which jumped by up to 366 ms while the host clock was adjusted. This is why the published median is over the 5 clean passes.
