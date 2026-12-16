-- D1: What revenue did each depot earn per month, and how many hires came back?
WITH monthly_count AS (
    SELECT d.depot_name,
        DATE_TRUNC('month', h.returned_date)::DATE AS revenue_month,
        CASE
            WHEN h.returned_date - h.hire_date = 0 THEN 1
            ELSE h.returned_date - h.hire_date
        END AS days_out,
        hl.day_rate,
        hl.hire_ref
    FROM depots d
    JOIN hires h
        ON d.depot_code = h.depot_code
    JOIN hire_lines hl
        ON h.hire_ref = hl.hire_ref
    WHERE h.returned_date IS NOT NULL
)
SELECT depot_name,
    revenue_month,
    COUNT(DISTINCT hire_ref) AS hires_returned,
    SUM(days_out * day_rate) AS revenue
FROM monthly_count
GROUP BY depot_name, revenue_month
ORDER BY depot_name, revenue_month;
-- Result: 12 depot-month rows. Clitheroe Yard November is £1,508.00 and Whalley Works September is £1,594.00 (same-day returns charged as 1 day).

-- D1b: Why COUNT(*) would give a bigger number than COUNT(DISTINCT hire_ref).
-- COUNT(*) would return a bigger number because joining to hire_lines creates multiple rows for the same hire_ref,
-- one for each different tool_code.

-- D2: These are hires not yet returned whose due date is before 1 Dec 2026.
SELECT h.hire_ref,
    c.customer_name,
    COALESCE(c.email, 'no email on file') AS contact_email,
    h.depot_code,
    h.due_date,
    '2026-12-01':: DATE - h.due_date AS days_overdue
FROM hires h
JOIN customers c
ON h.customer_id = c.customer_id
WHERE h.due_date < '2026-12-01':: DATE
 AND h.returned_date IS NULL
ORDER BY days_overdue DESC;
-- Result: 10 overdue, unreturned hires found, ordered from most overdue (72 days) to least overdue (1 day). One customer has no email on file.

-- D3: Dead stock. Tools that have never been hired.
SELECT d.depot_name,
    t.tool_code,
    t.tool_name
FROM tools t
JOIN depots d
ON t.depot_code = d.depot_code
WHERE NOT EXISTS (
    SELECT 1
    FROM hire_lines hl
    WHERE hl.tool_code = t.tool_code
)
ORDER BY t.tool_name;
-- Result: 3 dead-stock tools found that have never appeared in hire_lines are (Podium Steps, Rotavator and Wallpaper Stripper).

-- D4: What are the top 2 tools per category by number of hires?
-- Piles: one pile per category. Count: hire lines per tool. Rows out: positions 1 and 2 per category, ties included.
-- DENSE_RANK is used because tied tools share a position, and the next position is not skipped.
SELECT category,
    tool_name,
    times_hired,
    position
FROM (
    SELECT c.category_name AS category,
        t.tool_name,
        COUNT(hl.tool_code) AS times_hired,
        DENSE_RANK() OVER (PARTITION BY c.category_name ORDER BY COUNT(hl.tool_code) DESC) AS position
    FROM hire_lines hl
    JOIN tools t
        ON hl.tool_code = t.tool_code
    JOIN categories c
        ON c.category_id = t.category_id
    GROUP BY c.category_name, hl.tool_code, t.tool_name
) AS ranked_tools
WHERE position <= 2
ORDER BY category, position, tool_name;
-- Result: 12 rows across 5 categories, with ties in Access (positions 2) and Power Tools (positions 2).

-- D5: Quick repeat customers. Hires made 2 days or fewer after the same customer's previous hire.
SELECT customer_id,
    hire_ref,
    hire_date,
    previous_hire_date,
    hire_date - previous_hire_date AS days_since_previous
FROM (
    SELECT customer_id,
    hire_ref,
    hire_date,
    LAG(hire_date) OVER(PARTITION BY customer_id ORDER BY hire_date, hire_ref) AS previous_hire_date
FROM hires
ORDER BY customer_id
)
WHERE hire_date - previous_hire_date <= 2
    and previous_hire_date IS NOT NULL
ORDER BY days_since_previous DESC, customer_id;
-- Result: 19 quick repeat hires found, made within 0–2 days of the same customer's previous hire.

-- D6: Which customers spent more than the average customer's total spend?
WITH customer_hires AS (
    SELECT c.customer_id,
        c.customer_name,
        c.account_type,
        CASE
            WHEN h.returned_date - h.hire_date = 0 THEN 1
            ELSE h.returned_date - h.hire_date
        END AS days_out,
        hl.day_rate
    FROM customers c
    JOIN hires h
        ON c.customer_id = h.customer_id
    JOIN hire_lines hl
        ON h.hire_ref = hl.hire_ref
    WHERE h.returned_date IS NOT NULL
),
customer_total AS (
    SELECT customer_id,
        customer_name,
        account_type,
        SUM(day_rate * days_out) AS total_spend
    FROM customer_hires
    GROUP BY customer_id, customer_name, account_type
)
SELECT customer_name,
    account_type,
    total_spend
FROM customer_total
WHERE total_spend > (
    SELECT AVG(total_spend)
    FROM customer_total
)
ORDER BY total_spend DESC;
-- Result: 10 customers above the average customer total of £1,502.82. Fiona Booth is highest at £4,924.00.
-- AVG(total_spend) averages each customer's total spend, not individual hire costs.

-- D7: What is each depot's monthly revenue and running total?
WITH monthly_record AS (
    SELECT h.depot_code,
        DATE_TRUNC('month', h.returned_date)::DATE AS revenue_month,
        CASE
            WHEN h.returned_date - h.hire_date = 0 THEN 1
            ELSE h.returned_date - h.hire_date
        END AS days_out,
        hl.day_rate
    FROM hires h
    JOIN hire_lines hl
        ON hl.hire_ref = h.hire_ref
    WHERE h.returned_date IS NOT NULL
),
monthly_spend AS (
    SELECT depot_code,
        revenue_month,
        SUM(days_out * day_rate) AS monthly_revenue
    FROM monthly_record
    GROUP BY depot_code, revenue_month
)
SELECT depot_code,
    revenue_month,
    monthly_revenue,
    SUM(monthly_revenue) OVER (PARTITION BY depot_code ORDER BY revenue_month) AS running_revenue
FROM monthly_spend
ORDER BY depot_code, revenue_month;
-- Result: 12 rows. Running totals at November: BUR £9,961.50, CLI £11,809.00, LON £4,731.00, WHA £11,069.00.

-- D8: Lost customers. Customers who hired in October 2026 but not in November 2026.
SELECT c.customer_id,
    c.customer_name
FROM customers c
JOIN hires h
ON c.customer_id = h.customer_id
WHERE h.hire_date >= '2026-10-01':: DATE
    AND h.hire_date < '2026-11-01'::DATE

EXCEPT

SELECT c.customer_id,
    c.customer_name
FROM customers c
JOIN hires h
ON c.customer_id = h.customer_id
WHERE h.hire_date >= '2026-11-01':: DATE
    AND h.hire_date < '2026-12-01'::DATE
ORDER BY customer_id;
-- Result: 6 lost customers identified. They hired in October 2026 but had no hires in November 2026.
