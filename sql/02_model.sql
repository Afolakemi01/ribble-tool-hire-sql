-- C1: CREATE TABLE for the clean model from Part A. Include the right types (DATE, NUMERIC), PK, FK, UNIQUE, NOT NULL and CHECKs for the business rules.
DROP TABLE IF EXISTS hire_lines;
DROP TABLE IF EXISTS tools;
DROP TABLE IF EXISTS hires;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS depots;


CREATE TABLE depots (
    depot_code VARCHAR(5) PRIMARY KEY,
    depot_name TEXT NOT NULL,
    town TEXT NOT NULL
);

CREATE TABLE customers (
    customer_id VARCHAR(10) PRIMARY KEY,
    customer_name TEXT NOT NULL,
    email TEXT UNIQUE,
    account_type TEXT NOT NULL CHECK (account_type IN ('trade', 'personal'))
);

CREATE TABLE categories (
    category_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name TEXT NOT NULL UNIQUE
);

CREATE TABLE tools (
    tool_code VARCHAR(5) PRIMARY KEY,
    tool_name TEXT NOT NULL,
    category_id INTEGER NOT NULL REFERENCES categories(category_id),
    depot_code VARCHAR(5) NOT NULL REFERENCES depots(depot_code),
    day_rate NUMERIC(10,2) NOT NULL CHECK(day_rate > 0)
);

CREATE TABLE hires (
    hire_ref TEXT PRIMARY KEY,
    customer_id VARCHAR(10) NOT NULL REFERENCES customers(customer_id),
    depot_code VARCHAR(5) NOT NULL REFERENCES depots(depot_code),
    hire_date DATE NOT NULL,
    due_date DATE NOT NULL,
    returned_date DATE,
    CHECK(due_date >= hire_date),
    CHECK (returned_date >= hire_date)
);

CREATE TABLE hire_lines (
    hire_ref TEXT NOT NULL REFERENCES hires(hire_ref) ON DELETE RESTRICT,
    tool_code VARCHAR(5) NOT NULL REFERENCES tools(tool_code) ON DELETE RESTRICT,
    day_rate NUMERIC(10,2) NOT NULL CHECK(day_rate > 0),
    PRIMARY KEY (hire_ref, tool_code)
);

-- Why RESTRICT?
-- It prevents a hire or tool from being deleted while it is referenced by a hire line.
-- This is useful because you want to preserve historical hire records.

-- C2: C2 Load from staging inside one transaction: clean the values (TRIM, UPPER/LOWER, blank to NULL, casting) and skip bad rows.

BEGIN;
INSERT INTO depots (depot_code, depot_name, town)
SELECT TRIM(UPPER(depot_code)),
    TRIM(INITCAP(depot_name)),
    TRIM(INITCAP(town))
FROM stg_depots
ON CONFLICT (depot_code) DO NOTHING;

INSERT INTO customers (customer_id, customer_name, email, account_type)
SELECT TRIM(UPPER(customer_id)),
    TRIM(INITCAP(customer_name)),
    NULLIF (TRIM(LOWER(email)), ''),
    TRIM(LOWER(account_type))
FROM stg_customers
WHERE TRIM(UPPER(account_type)) in ('TRADE', 'PERSONAL')
    AND TRIM(customer_id) <> ''
    AND customer_id IS NOT NULL
ON CONFLICT (customer_id) DO NOTHING;

INSERT INTO categories (category_name)
SELECT DISTINCT TRIM(INITCAP(category))
FROM stg_tools
WHERE TRIM(category) <> ''
    AND category IS NOT NULL
ON CONFLICT(category_name) DO NOTHING;

INSERT INTO tools (tool_code, tool_name, category_id, depot_code, day_rate)
SELECT
    TRIM(UPPER(st.tool_code)),
    TRIM(INITCAP(st.tool_name)),
    c.category_id,
    d.depot_code,
    TRIM(st.day_rate)::NUMERIC
FROM stg_tools st
JOIN categories c
    ON c.category_name = TRIM(INITCAP(st.category))
JOIN depots d
    ON d.depot_code = TRIM(UPPER(st.depot_code))
WHERE TRIM(st.day_rate) ~ '^[0-9]+(\.[0-9]+)?$'
  AND TRIM(st.day_rate)::NUMERIC > 0
  AND st.tool_code IS NOT NULL
  AND TRIM(st.tool_code) <> ''
  AND st.category IS NOT NULL
  AND TRIM(st.category) <> ''
ON CONFLICT (tool_code) DO NOTHING;

INSERT INTO hires (
    hire_ref,
    customer_id,
    depot_code,
    hire_date,
    due_date,
    returned_date
)
SELECT
    TRIM(UPPER(sh.hire_ref)),
    c.customer_id,
    d.depot_code,
    TRIM(sh.hire_date)::DATE,
    TRIM(sh.due_date)::DATE,
    NULLIF(TRIM(sh.returned_date), '')::DATE
FROM stg_hires sh
JOIN customers c
    ON TRIM(UPPER(sh.customer_id)) = c.customer_id
JOIN depots d
    ON TRIM(UPPER(sh.depot_code)) = d.depot_code
WHERE sh.hire_ref IS NOT NULL
  AND TRIM(sh.hire_ref) <> ''
  AND pg_input_is_valid(TRIM(sh.hire_date), 'DATE')
  AND pg_input_is_valid(TRIM(sh.due_date), 'DATE')
  AND (
      NULLIF(TRIM(sh.returned_date), '') IS NULL
      OR pg_input_is_valid(TRIM(sh.returned_date), 'DATE')
  )
  AND TRIM(sh.hire_date)::DATE <= TRIM(sh.due_date)::DATE
ON CONFLICT (hire_ref) DO NOTHING;

INSERT INTO hire_lines (hire_ref, tool_code, day_rate)
SELECT
    h.hire_ref,
    t.tool_code,
    t.day_rate
FROM stg_hire_lines sl
JOIN hires h
    ON TRIM(UPPER(sl.hire_ref)) = h.hire_ref
JOIN tools t
    ON TRIM(UPPER(sl.tool_code)) = t.tool_code
ON CONFLICT (hire_ref, tool_code) DO NOTHING;

-- C3: Reconciliation
-- Expected rows: depots 4, customers 28, categories 5,
-- tools 23, hires 117, hire_lines 190.

SELECT 'depots' AS table_name, COUNT(*) AS rows_loaded FROM depots
UNION ALL
SELECT 'customers', COUNT(*) FROM customers
UNION ALL
SELECT 'categories', COUNT(*) FROM categories
UNION ALL
SELECT 'tools', COUNT(*) FROM tools
UNION ALL
SELECT 'hires', COUNT(*) FROM hires
UNION ALL
SELECT 'hire_lines', COUNT(*) FROM hire_lines;

-- C4a: Find hires that have no matching hire_lines.
SELECT h.hire_ref
FROM hires h
LEFT JOIN hire_lines hl
    ON h.hire_ref = hl.hire_ref
WHERE hl.hire_ref IS NULL;

-- C4b: Find hire lines where the tool belongs to a different depot.
SELECT
    hl.hire_ref,
    hl.tool_code,
    h.depot_code AS hire_depot,
    t.depot_code AS tool_depot
FROM hire_lines hl
JOIN hires h
    ON hl.hire_ref = h.hire_ref
JOIN tools t
    ON hl.tool_code = t.tool_code
WHERE h.depot_code <> t.depot_code;

-- C3/C4 checks completed. Commit only after reconciliation matches.
COMMIT;





