-- Deterministic benchmark expansion for the employee-reporting experiment.
-- The generated rows are reproducible and do not change the table structure.
INSERT INTO employees (name, department, salary, hire_date)
SELECT
    'Employee ' || g,
    CASE
        WHEN g % 10 = 0 THEN 'Sales'
        WHEN g % 10 IN (1, 2, 3, 4) THEN 'Engineering'
        WHEN g % 10 IN (5, 6, 7) THEN 'HR'
        ELSE 'Finance'
    END,
    30000 + ((g * 37) % 90001),
    DATE '2010-01-01' + ((g * 13) % 5000)
FROM generate_series(1, 200000) AS series(g);

ANALYZE employees;
