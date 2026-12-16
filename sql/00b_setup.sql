CREATE TABLE hires_big AS
SELECT g AS hire_id,
       (ARRAY['CLI','LON','BUR','WHA'])[1 + g % 4] AS depot_code,
       DATE '2021-01-01' + (g % 2160) AS hire_date,
       1 + (g % 500) AS customer_no
FROM generate_series(1, 1500000) AS g;

ANALYZE hires_big;
