# Ribble Tool Hire: Data Model, Data Quality and Hire Reporting (PostgreSQL)

Ribble Tool Hire rents tools from four depots across the Ribble Valley. Its bookings were kept in a spreadsheet. The export contained duplicates, broken references, inconsistent text and impossible dates.

This project replaces the spreadsheet with a constrained relational model in PostgreSQL. It profiles and cleans the raw export, loads it inside a single transaction, and answers the operations manager's questions on revenue, late returns, stock use and customer behaviour.

## Tech stack
PostgreSQL 18 · SQL (CTEs, window functions, set operations) · Mermaid (ER diagram) · Git / GitHub

## Repository structure
```
sql/00_setup.sql        Raw spreadsheet export loaded into five TEXT staging tables
sql/01_profile.sql      Data-quality profiling of the staging data
sql/02_model.sql        Clean schema with constraints and the transactional load
sql/03_report.sql       Business questions D1–D8
sql/04_performance.sql  Index tuning on a 1.5M-row test table, and scaling notes
docs/data_model.md      Entities, cardinality, key choices and the ER diagram
```

## Data model
Six tables: `depots`, `customers`, `categories`, `tools`, `hires` and `hire_lines`. The full design is in [docs/data_model.md](docs/data_model.md).

- **Natural keys** are used where the business already has a stable code: `depot_code`, `customer_id`, `tool_code` and `hire_ref`. **Categories** have an `IDENTITY` surrogate key, because the business has no code for them.
- **`hire_lines`** resolves the many-to-many relationship between hires and tools. Its grain is one row per tool per hire, and its composite primary key `(hire_ref, tool_code)` stops the same tool appearing twice on one hire.
- **Category is a lookup table, account type is a CHECK.** Head office adds categories several times a year, so they live in a table. Account type has been fixed at trade/personal for 20 years, so a CHECK constraint is enough.
- **Day rate is captured on each hire line.** A later price change to a tool doesn't rewrite the value of past hires.
- **Deletes are restricted.** Foreign keys from `hire_lines` use `ON DELETE RESTRICT`, so a hire or tool with history can't be deleted.
- **Two rules are checked by query rather than by constraint.** One is that every hire has at least one tool. The other is that a hire only uses tools from its own depot.

## Data-quality findings
Profiling found the following problems in the export. Each was handled during the load.

| Problem | Count | Handling |
|---|---|---|
| Exact duplicate rows (tools T017, customer C1012, hire RH-1061) | 3 | Loaded once |
| Duplicate tool on the same hire (RH-1019 / T013) | 1 | Rejected by the composite key |
| Tool linked to a non-existent depot (T099 → ACC) | 1 | Not loaded |
| Tool with a negative day rate (T024, −15.00) | 1 | Not loaded |
| Hire linked to a non-existent customer (RH-1034 → C9999) | 1 | Not loaded |
| Hire due before it started (RH-1021) | 1 | Not loaded |
| Hire line for a non-existent hire (RH-9999) | 1 | Not loaded |
| Hire lines whose parent hire or tool was rejected | 3 | Not loaded |
| Blank `''` values mixed with NULL (1 email, 1 return date) | 2 | Converted to NULL |
| Inconsistent spellings (10 category, 6 account-type and 8 depot-code variants) | — | Standardised to 5, 2 and 4 values |

**Loaded:** 4 depots · 28 customers · 5 categories · 23 tools · 117 hires · 190 hire lines. These counts were reconciled against the expected counts from profiling before the transaction was committed.

**Business-rule breaks left for review:** one hire with no tools (RH-1119), and two hire lines using a tool from another depot (RH-1041 / T018, RH-1072 / T008).

## Key findings (as at 1 December 2026)
- **Revenue, Sep–Nov 2026: £37,570.50.** Clitheroe Yard earned £11,809.00, Whalley Works £11,069.00, Burnley Road £9,961.50 and Longridge Depot £4,731.00. The strongest single month was Clitheroe Yard in October (£9,611.00).
- **Overdue returns:** 10 hires are past their due date. The oldest, RH-1100, is 72 days late, and one overdue customer has no email on file.
- **Dead stock:** 3 tools have never been hired (Podium Steps, Rotavator, Wallpaper Stripper).
- **Most hired tools:** the Chainsaw has 24 hires, the most of any tool. It's followed by the Floor Sander (16) and the Extension Ladder 6m (15).
- **Repeat demand:** 19 hires came within 2 days of the same customer's previous hire.
- **High-value customers:** 10 customers spent more than the average customer total of £1,502.82. The highest was £4,924.00.
- **Lost customers:** 6 customers hired in October but not in November.

## Performance
On a 1.5-million-row test table, the weekly depot report ran as a parallel sequential scan in 48.96 ms. A B-tree index on `hire_date` changed the plan to a bitmap index scan, and the query took 6.46 ms, about 7.6× faster.

For a dashboard that refreshes every 30 seconds, the recommended set-up is a read replica. It keeps load off the primary, at the cost of a small replication lag. At around 50 million rows, monthly range partitioning on `hire_date` would let date-filtered queries skip whole partitions.

## How to run
```bash
createdb ribble_hire
psql -d ribble_hire -f sql/00_setup.sql
psql -d ribble_hire -f sql/01_profile.sql
psql -d ribble_hire -f sql/02_model.sql
psql -d ribble_hire -f sql/03_report.sql
psql -d ribble_hire -f sql/04_performance.sql
```

## Limitations and future improvements
- The two cross-depot rules are checked by query, not enforced. A trigger could block them at insert time.
- Rejected rows are counted but not kept. A quarantine table holding each rejected row and its reason would give a full audit trail.
- Revenue covers returned hires only. Tools still out on hire are not accrued.
- The load is a full reload. A production version would load incrementally.
