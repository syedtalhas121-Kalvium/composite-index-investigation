# Changes: Composite Index Investigation

## Objective

The investigated query filters `employees` with an equality predicate on `department` and a range predicate on `salary`:

```sql
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;
```

The original schema created the composite index in the following order:

```sql
CREATE INDEX idx_salary_department ON employees (salary, department);
```

## Original index and observed issue

The original index begins with `salary`, even though the query's most useful narrowing condition is the equality predicate on `department`. Because a B-tree index is ordered from its first key onward, PostgreSQL cannot treat `department` as a leading search boundary when it starts with a salary range. The index can still be considered for the salary predicate, but it does not match the complete access pattern.

The experiment first removes both composite indexes and captures a baseline plan. It then recreates `(salary, department)`, runs `ANALYZE`, and captures the same `EXPLAIN (ANALYZE, BUFFERS, VERBOSE)` query. Finally, it replaces the original index with `(department, salary)` and captures the corrected plan.

## Incorrect-order experiment

```sql
DROP INDEX IF EXISTS idx_department_salary;
DROP INDEX IF EXISTS idx_salary_department;
CREATE INDEX idx_salary_department ON employees (salary, department);
ANALYZE employees;

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;
```

The incorrect ordering is ineffective for the query because the leading index key is the range-filtered column. The planner may use a partial index condition, a bitmap plan, or a sequential scan depending on table size and selectivity; the important design limitation is that `department` is not available as the leading index restriction.

## Corrected index

```sql
DROP INDEX idx_salary_department;
CREATE INDEX idx_department_salary ON employees (department, salary);
ANALYZE employees;

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;
```

The corrected index matches the query pattern. PostgreSQL can first locate the contiguous `department = 'Sales'` portion of the index and then apply the `salary > 50000` range within that portion. This reduces the number of heap pages and rows that must be examined when the predicates are selective enough to justify an index-based plan.

## Left-most prefix rule

For a B-tree index such as `(department, salary, hire_date)`, the leading column is the first navigation key. Queries constrained by `department` can use the index efficiently; queries constrained by both `department` and `salary` can use both leading keys. A query that skips `department` and filters only on `salary` cannot navigate the index as efficiently because rows with the same salary are not stored as one contiguous leading-key region.

Therefore, index column order must reflect the expected query access pattern. Equality predicates commonly come before range predicates, and additional columns should be added only when they support real query patterns and justify their write and storage cost.

## Validation evidence

The reproducible SQL is in [`db/experiment.sql`](db/experiment.sql), and the optional deterministic data expansion is in [`db/benchmark_data.sql`](db/benchmark_data.sql). The executed output is stored in `evidence/experiment-output.txt` after running:

```bash
mkdir -p evidence
psql -d employee_reporting -f db/experiment.sql | tee evidence/experiment-output.txt
```

The exact node types and execution times below are recorded from the PostgreSQL run in this repository. The corrected index reduced execution time from 30.299 ms with the ineffective index to 6.653 ms, a measured reduction of approximately **78.08%** on this benchmark.

| Experiment state | Planner node | Execution time | Interpretation |
|---|---|---:|---|
| No composite index | `Seq Scan` | 30.353 ms | The planner scans all 200,008 rows and filters 184,494 of them. |
| `(salary, department)` | `Seq Scan` | 30.299 ms | The incorrect order does not reduce the scan; the planner still scans all rows. |
| `(department, salary)` | `Bitmap Heap Scan` with `Bitmap Index Scan` | 6.653 ms | The corrected order supplies both predicates as an index condition and reduces the heap work. |

## References

[1]: https://www.postgresql.org/docs/current/indexes-multicolumn.html "PostgreSQL documentation: Multicolumn indexes"

[2]: https://www.postgresql.org/docs/current/using-explain.html "PostgreSQL documentation: Using EXPLAIN"

[1] [2]
