\set ON_ERROR_STOP on

\echo '=== Composite index investigation ==='
\echo 'Query: department = Sales AND salary > 50000'

DROP INDEX IF EXISTS idx_salary_department;
DROP INDEX IF EXISTS idx_department_salary;
ANALYZE employees;

\echo ''
\echo '=== 1. Baseline: no composite index ==='
EXPLAIN (ANALYZE, BUFFERS, VERBOSE, COSTS, SUMMARY)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;

\echo ''
\echo '=== 2. Incorrect order: (salary, department) ==='
CREATE INDEX idx_salary_department ON employees (salary, department);
ANALYZE employees;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE, COSTS, SUMMARY)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;

DROP INDEX idx_salary_department;

\echo ''
\echo '=== 3. Correct order: (department, salary) ==='
CREATE INDEX idx_department_salary ON employees (department, salary);
ANALYZE employees;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE, COSTS, SUMMARY)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;

\echo ''
\echo '=== 4. Corrected index metadata ==='
SELECT indexname, indexdef
FROM pg_indexes
WHERE tablename = 'employees'
ORDER BY indexname;
