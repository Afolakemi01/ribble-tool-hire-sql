-- B1: Row count of each staging table, in one result. Alias the columns table_name and row_count.
SELECT 'stg_depots' AS table_name, COUNT(*) AS row_count
FROM stg_depots

UNION ALL

SELECT 'stg_customers', COUNT(*)
FROM stg_customers

UNION ALL

SELECT 'stg_hires', COUNT(*)
FROM stg_hires

UNION ALL

SELECT 'stg_tools', COUNT(*)
FROM stg_tools

UNION ALL

SELECT 'stg_hire_lines', COUNT(*)
FROM stg_hire_lines;

-- Result: stg_depots: 4 rows, stg_customers: 29 rows, stg_hires: 120 rows, stg_tools: 26 rows, stg_hire_lines: 195 rows.

-- B2: Exact duplicate rows in stg_tools, stg_customers and stg_hires.
SELECT tool_code,
    tool_name,
    category,
    depot_code,
    day_rate,
    COUNT (*) AS duplicates
FROM stg_tools
GROUP BY tool_code,
    tool_name,
    category,
    depot_code,
    day_rate
HAVING COUNT(*) > 1;
-- Result: Exact duplicate row found for tool T017 (Cement Mixer), appearing 2 times.

SELECT customer_id,
    customer_name,
    email,
    account_type,
    COUNT (*) AS duplicates
FROM stg_customers
GROUP BY customer_id,
    customer_name,
    email,
    account_type
HAVING COUNT(*) > 1;
-- Result: Exact duplicate row found for customer C1012 (Lucy Lowe), appearing 2 times.

SELECT hire_ref,
    customer_id,
    depot_code,
    hire_date,
    due_date,
    returned_date,
    COUNT(*)
FROM stg_hires
GROUP BY hire_ref,
    customer_id,
    depot_code,
    hire_date,
    due_date,
    returned_date
HAVING COUNT(*) > 1;
-- Result: Exact duplicate found at hire RH-1061, appearing 2 times.

-- B3: Duplicate (hire_ref, tool_code) pairs in stg_hire_lines.
SELECT *
FROM(
    SELECT hire_ref,
        tool_code,
        COUNT(*) AS duplicate_check
    FROM stg_hire_lines
    GROUP BY hire_ref, tool_code
)
WHERE duplicate_check > 1;
-- Result: One duplicate hire_ref/tool_code pair found: RH-1019 and T013, appearing more than once in stg_hire_lines.

-- B4 Orphans: tools with no depot, hires with no customer, lines with no hire, and lines with no tool.
-- checking for orphan tools with no real depot code.
SELECT tool_code,
    TRIM(LOWER(depot_code)) AS depot_code
FROM stg_tools st
WHERE NOT EXISTS (
    SELECT 1
    FROM stg_depots sp
    WHERE TRIM(LOWER(st.depot_code)) = TRIM(LOWER(sp.depot_code))
);
-- Result: T099 has an orphan depot_code (ACC), which does not exist in stg_depots.

-- checking for orphan hires with no real customer id.
SELECT hire_ref,
    TRIM(LOWER(customer_id)) AS customer_id
FROM stg_hires sh
WHERE NOT EXISTS (
    SELECT 1
    FROM stg_customers sc
    WHERE TRIM(LOWER(sh.customer_id)) = TRIM(LOWER(sc.customer_id))
);
-- Result: RH-1034 has an orphan customer_id c9999 which does not exist in stg_customers.

-- checking for orphan hire lines with no hires.
SELECT TRIM(LOWER(hire_ref)) AS hire_ref
FROM stg_hire_lines shl
WHERE NOT EXISTS (
    SELECT 1
    FROM stg_hires sh
    WHERE TRIM(LOWER(shl.hire_ref)) = TRIM(LOWER(sh.hire_ref))
);
-- Result: One orphan hire_ref (RH-9999) exists in stg_hire_lines and does not exist in stg_hires.

-- checking for orphan lines with no tools
SELECT TRIM(tool_code) AS tool_code
FROM stg_hire_lines shl
WHERE NOT EXISTS (
    SELECT 1
    FROM stg_tools st
    WHERE TRIM(shl.tool_code) = TRIM(st.tool_code)
);
-- Result: No orphan tool_code values found in stg_hire_lines.

-- B5: Broken business rules: a non-positive day rate, or a due date before the hire date.
-- checking non-positive day rate
SELECT *
FROM stg_tools
WHERE TRIM(day_rate):: NUMERIC <= 0;
-- Result: tool T024 has a non positive day rate of -15.00

-- checking a due date before hire date
SELECT *
FROM stg_hires
WHERE TRIM(due_date):: DATE < TRIM(hire_date):: DATE;
-- Result: Hire RH-1021 has a due date earlier than its hire date

-- B6: For email and returned_date: how many are NULL, and how many are blank ''? Show them as separate numbers.
-- checking for null and blank counts in customers.
SELECT
    COUNT(*) FILTER (WHERE email IS NULL) AS null_count,
    COUNT(*) FILTER (WHERE TRIM(email) = '') AS blank_count
FROM stg_customers;
-- Result: There are 2 null count and 1 blank count in the customers table.

-- checking for null and blank counts in hires.
SELECT
    COUNT(*) FILTER (WHERE returned_date IS NULL) AS null_count,
    COUNT(*) FILTER (WHERE TRIM(returned_date) = '') AS blank_count
FROM stg_hires;
-- Result: There are 13 null counts and 1 blank count in hires.

-- Why the difference matters:
-- NULL::DATE simply returns NULL, but ''::DATE throws an error
-- (invalid input syntax for type date: ""), which would stop the whole load.
-- So blanks must be converted to NULL before casting, which C2 does with NULLIF(TRIM(returned_date), '').

-- B7: Inconsistent text: the distinct raw values of category, account_type and the hires' depot_code.
SELECT DISTINCT category
FROM stg_tools;
-- Result: 10 distinct raw category values found, with inconsistent capitalisation and spacing.

SELECT DISTINCT account_type
FROM stg_customers;
-- Result: 6 distinct raw account_type values found, with inconsistent capitalisation and spacing.

SELECT DISTINCT depot_code
FROM stg_hires;
-- Result: 8 distinct raw depot_code values found in stg_hires, with inconsistent capitalisation.
