-- E1: Write the query: hires per depot for the week 23–29 Nov 2026.
EXPLAIN ANALYZE
    SELECT depot_code,
    COUNT(*) AS hires
FROM hires_big
WHERE hire_date BETWEEN '2026-11-23' AND '2026-11-29'
GROUP BY depot_code;
-- Scan type: Parallel Sequential Scan. PostgreSQL scanned the table in parallel and filtered rows by hire_date.
-- Execution time: 48.958 ms.

-- E2: Add the index that fixes it, then run EXPLAIN ANALYZE again
CREATE INDEX idx_hires_big_hire_date
ON hires_big(hire_date);

EXPLAIN ANALYZE
    SELECT depot_code,
    COUNT(*) AS hires
FROM hires_big
WHERE hire_date BETWEEN '2026-11-23' AND '2026-11-29'
GROUP BY depot_code;
-- Scan type: Bitmap Index Scan followed by Bitmap Heap Scan. PostgreSQL used the hire_date index to locate matching rows.
-- Execution time: 6.460 ms, compared with 48.958 ms before indexing.
-- Performance improved by approximately 7.6 times.

-- E3: If the manager wants a live dashboard that queries this data every 30 seconds while staff are taking bookings. Should it read from the primary or a replica, and what's the catch? And if hires_big grows to 50 million rows and almost every query filters by date, would you add more indexes or partition by month, and why?
-- A live dashboard should read from a read replica to reduce the workload on the primary database, leaving it free to handle staff bookings. The catch is that replication can have a slight delay, so the dashboard may not always show the latest data.
-- If hires_big grows to 50 million rows and most queries filter by date, I would consider partitioning by month. This allows PostgreSQL to scan only the relevant monthly partitions instead of searching the entire table, improving query performance.
