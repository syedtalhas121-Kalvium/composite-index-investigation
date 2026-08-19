# Composite Index Investigation

## Project overview

This project investigates why a composite index can fail to provide the expected benefit when its column order does not match a query's access pattern. The database is a small employee-reporting schema, and the main query filters by an equality predicate on `department` and a range predicate on `salary`.

The experiment compares two indexes:

```sql
-- Initial and intentionally ineffective order for this access pattern
CREATE INDEX idx_salary_department ON employees (salary, department);

-- Correct order: equality predicate first, range predicate second
CREATE INDEX idx_department_salary ON employees (department, salary);
```

The complete experiment is in [`db/experiment.sql`](db/experiment.sql). The script can run against the small seed dataset or against the larger deterministic benchmark dataset.

## Repository structure

```text
.
├── README.md
├── Changes.md
└── db/
    ├── benchmark_data.sql  # Optional deterministic data expansion for plan comparison
    ├── experiment.sql      # Baseline, incorrect-index, and corrected-index tests
    ├── queries.sql         # Query and EXPLAIN statements used in the investigation
    ├── sample_data.sql     # Small starter dataset
    └── schema.sql          # Employees table and original index
```

## Requirements

PostgreSQL 12 or later and the `psql` command-line client are required. The SQL uses `EXPLAIN (ANALYZE, BUFFERS, VERBOSE)` so that the planner's chosen scan and buffer activity are visible.

## Setup

Create a database and load the starter schema and data:

```bash
createdb employee_reporting
psql -d employee_reporting -f db/schema.sql
psql -d employee_reporting -f db/sample_data.sql
```

For a meaningful planner comparison, expand the table with the deterministic benchmark data. A tiny table is commonly served faster by a sequential scan even when an index is valid, so this step avoids treating that cost-based choice as an index-design conclusion:

```bash
psql -d employee_reporting -f db/benchmark_data.sql
```

## Run the investigation

Run the full experiment as follows:

```bash
mkdir -p evidence
psql -d employee_reporting -f db/experiment.sql | tee evidence/experiment-output.txt
```

The script runs the same query in three states:

1. With no composite index.
2. With the original `(salary, department)` ordering.
3. With the corrected `(department, salary)` ordering.

The script also runs `ANALYZE` after each data/index change. Do not use `SET enable_seqscan = off` for the primary comparison; the goal is to observe the planner's normal cost-based decision.

## Query under investigation

```sql
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;
```

The corrected index places the equality-filtered column first and the range-filtered column second. This lets PostgreSQL narrow the index traversal to the `Sales` portion before applying the salary range. With the incorrect ordering, PostgreSQL begins with a salary range and cannot use `department` as the leading index restriction in the same way.

## Expected result

On the benchmark dataset, the no-index case should use a sequential scan, while the corrected index should allow an index-based plan. The original index may still be considered for the salary range, but it cannot use `department` as the leading key; its usefulness depends on table statistics, selectivity, and the planner's cost model. The exact node (`Index Scan`, `Bitmap Index Scan`, or `Bitmap Heap Scan`) and timing can vary by PostgreSQL version and machine.

The evidence and explanation are recorded in [`Changes.md`](Changes.md).

## References

[1]: https://www.postgresql.org/docs/current/indexes-multicolumn.html "PostgreSQL documentation: Multicolumn indexes"

[2]: https://www.postgresql.org/docs/current/using-explain.html "PostgreSQL documentation: Using EXPLAIN"

> PostgreSQL's multicolumn B-tree indexes are most efficient when query constraints include the leading index columns; `EXPLAIN ANALYZE` executes the query and reports the actual plan and timing. See the official documentation in [1] and [2].
