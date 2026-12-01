# SQL Server Index Health Benchmark 2027: test case collection

This folder describes the 24 test cases of the SQL Server Index Health Benchmark 2027. Each case has its own subfolder, named after its case number (1.1 to 6.4). Each case description explains what was tested, how the test was performed, and which metrics were measured. The folder also holds the scripts and data that produced the result, so a reader can check or reproduce the case.

The benchmark compares the same query or database operation against two states of one database, with indexing as the only difference. It runs on SQL Server 2025 CU10 (17.0.5035.5) in a Linux container, on a virtual machine with 4 vCPUs and a virtual SSD. The conditions are the same across all cases, and they are described in each case file.

## Contents

| Case | Title | Folder |
| --- | --- | --- |
| 1.1 | How much does a missing index on a search column cost? | [1.1/](1.1/) |
| 1.2 | Why is TOP 100 … ORDER BY slow without an index? | [1.2/](1.2/) |
| 1.3 | Does a date-range query need its own index? | [1.3/](1.3/) |
| 1.4 | Can SQL Server use an index for LIKE searches? | [1.4/](1.4/) |
| 2.1 | What does an unused index cost on INSERT? | [2.1/](2.1/) |
| 2.2 | How much do exact duplicate indexes cost? | [2.2/](2.2/) |
| 2.3 | How much do extra indexes slow down UPDATE? | [2.3/](2.3/) |
| 2.4 | Should you drop a left-prefix duplicate index? | [2.4/](2.4/) |
| 3.1 | How much does fragmentation slow down range scans? | [3.1/](3.1/) |
| 3.2 | Fragmentation or page density: which one should you monitor? | [3.2/](3.2/) |
| 3.3 | Does index fragmentation slow down singleton lookups? | [3.3/](3.3/) |
| 3.4 | Does fragmentation matter on a cold-cache full scan? | [3.4/](3.4/) |
| 4.1 | How much do stale statistics cost? | [4.1/](4.1/) |
| 4.2 | Does REORGANIZE update statistics? | [4.2/](4.2/) |
| 4.3 | What does REORGANIZE actually give you? | [4.3/](4.3/) |
| 4.4 | Is REBUILD worth its cost? | [4.4/](4.4/) |
| 5.1 | Can statistics-only maintenance replace index rebuilds? | [5.1/](5.1/) |
| 5.2 | How much maintenance time do thresholds save over rebuilding everything? | [5.2/](5.2/) |
| 5.3 | Is a nightly rebuild of every index worth it? | [5.3/](5.3/) |
| 5.4 | Do the classic 5% / 30% thresholds pay off? | [5.4/](5.4/) |
| 6.1 | Are INCLUDE columns free? | [6.1/](6.1/) |
| 6.2 | IDENTITY or GUID as a clustered key? | [6.2/](6.2/) |
| 6.3 | When does a filtered index beat a full index? | [6.3/](6.3/) |
| 6.4 | Is columnstore only for data warehouses? | [6.4/](6.4/) |

Groups: 1 missing indexes, 2 unused and duplicate indexes, 3 fragmentation and page density, 4 rebuild, reorganize and statistics, 5 maintenance automation, 6 choosing an index structure.

## What is in each case folder

- `case-X-Y.md`: the case description. It has the setup, the exact workload SQL, the method, the result table with min–max ranges, the decision rule and the finding. Groups 3 and 5 also include the shared setup for that group.
- `case-X-Y.sql`: the case script as run. Cases 5.1–5.4 share `case-5-run-strategy.sql`, where the strategy is set by variables at the top of the script.
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: the setup shared by every case. These setup scripts are identical across all case folders. The case scripts depend on them.
- `plans/`: the actual execution plans captured for the case, where available (`.sqlplan`).
- `results-compare_ab.csv`, `results-index_state.csv`, `results-extra_metrics.csv`: the case-specific rows extracted from the final benchmark results. Only the files that have rows for the case are present. The timestamps in these files are the times of the recorded runs.
- `group5-passes-report.txt`: for cases 5.1–5.4, the median and min–max values for each pass in all four strategies.
- `findings-excerpt.md`: the findings for this case: the result tables, plan references and notes on spread.

## How to reproduce a case

1. Start SQL Server 2025 CU10 with the settings in `00-server-config.sql` (max server memory 8,192 MB, MAXDOP 4, cost threshold for parallelism 50). Run `00-server-config.sql` once per instance.
2. Run `01-results-db.sql` to create the results database. The case scripts write their measurements there.
3. Run `02-bench-db.sql` and then `03-harness.sql`. Loading takes about 3 to 10 minutes.
4. Run `04-baseline-backup.sql` once to take the baseline backup. `restore-baseline.sql` restores from this backup.
5. For each case, run `restore-baseline.sql`, then the case script. For example, case 1.1 is `case-1-1.sql`. Each case starts from the restored baseline.
6. Cases 5.1–5.4: set the two variables at the top of `case-5-run-strategy.sql` to one strategy (N, R, S or T). Run it from `restore-baseline.sql` once per strategy. The results of the four strategies can then be compared. Run five complete passes to calculate the median across passes.

Each case script writes its results to the results database. The values in the case descriptions are the medians from those results.

## Conventions

- **Runs:** median of five runs per variant, with minimum and maximum values in brackets. Exceptions: 11 runs for Case 2.1 and the Case 2.4 INSERT, because those INSERTs are bimodal. Group 5 uses the median over five complete passes.
- **Cold cache:** `CHECKPOINT` and `DBCC DROPCLEANBUFFERS` before each run. **Warm cache:** one untimed run, then the timed runs.
- **Write workloads:** warm cache. The rows are removed or restored after each run, outside the measured window, and the log is backed up after each run.
- **Change column:** B relative to A, unless the table header says otherwise. Ratios match those reported in the findings.
- **Data:** every table is generated from the row number, so every run and every reader gets the same data. Checksums are verified for both A and B.

## Limitations

- These are lab results on one hardware configuration: a 4 vCPU virtual machine with a virtual SSD disk. The results depend on that configuration and on the software versions listed above. In other environments, results may vary.
- Every case is a single-session workload. Concurrency effects, such as blocking during maintenance, are out of scope.
- The benchmark measures index structures and maintenance choices. It does not measure the full cost of those choices in an application, such as application-side latency or the effect of many concurrent writers.
