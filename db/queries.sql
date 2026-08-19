-- Query under investigation.
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;

-- Inspect the normal planner decision.
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;

-- Incorrect composite index: the range column is first.
DROP INDEX IF EXISTS idx_department_salary;
DROP INDEX IF EXISTS idx_salary_department;
CREATE INDEX idx_salary_department ON employees (salary, department);
ANALYZE employees;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;

-- Correct composite index: the equality column is first.
DROP INDEX idx_salary_department;
CREATE INDEX idx_department_salary ON employees (department, salary);
ANALYZE employees;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT id, name, department, salary, hire_date
FROM employees
WHERE department = 'Sales'
  AND salary > 50000;
