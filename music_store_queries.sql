-- =====================================================================
-- Music Store Sales Analysis (PostgreSQL)
-- Database : 11 tables restored from Music_Store_database.sql
-- Period   : January 2017 to December 2020
--
-- Notes on the data
--   * first_name and last_name are CHAR(50), so they are padded with
--     spaces. TRIM() removes the padding.
--   * Money is stored as DOUBLE PRECISION. It is cast to NUMERIC before
--     rounding so that totals print to two decimals.
--   * employee_id is VARCHAR but customer.support_rep_id is INTEGER, so
--     one side has to be cast before the two tables can be joined.
-- =====================================================================


-- ---------------------------------------------------------------------
-- PART 0: DATA CHECKS (run these before trusting any result)
-- ---------------------------------------------------------------------

-- C1. Does every invoice total equal the sum of its lines?
SELECT COUNT(*)                                          AS invoices_checked,
       COUNT(*) FILTER (WHERE ABS(i.total - l.line_total) > 0.005)
                                                         AS mismatches
FROM invoice i
JOIN (SELECT invoice_id, SUM(unit_price * quantity) AS line_total
      FROM invoice_line
      GROUP BY invoice_id) l ON l.invoice_id = i.invoice_id;


-- C2. Were tracks sold at their catalogue price?
--     LEFT JOIN keeps tracks that have no sales at all.
SELECT t.unit_price                                      AS list_price,
       COUNT(DISTINCT t.track_id)                        AS tracks,
       COUNT(DISTINCT il.track_id)                       AS tracks_sold,
       MIN(il.unit_price)                                AS lowest_sold_price,
       MAX(il.unit_price)                                AS highest_sold_price
FROM track t
LEFT JOIN invoice_line il ON il.track_id = t.track_id
GROUP BY t.unit_price
ORDER BY t.unit_price;


-- ---------------------------------------------------------------------
-- PART 1: AGGREGATION
-- ---------------------------------------------------------------------

-- Q1. What are the store's headline numbers?
SELECT COUNT(*)                                          AS invoices,
       COUNT(DISTINCT customer_id)                       AS customers,
       ROUND(SUM(total)::numeric, 2)                     AS revenue,
       ROUND((SUM(total) / COUNT(*))::numeric, 2)        AS avg_order_value,
       MIN(invoice_date)::date                           AS first_invoice,
       MAX(invoice_date)::date                           AS last_invoice
FROM invoice;


-- Q2. Which countries bring in the most revenue, and what share is that?
--     SUM(SUM(total)) OVER () adds up the grouped totals to get the
--     store-wide figure, so each country can be shown as a percentage.
SELECT billing_country                                   AS country,
       COUNT(DISTINCT customer_id)                       AS customers,
       COUNT(*)                                          AS invoices,
       ROUND(SUM(total)::numeric, 2)                     AS revenue,
       ROUND((100 * SUM(total) / SUM(SUM(total)) OVER ())::numeric, 1)
                                                         AS revenue_share_pct
FROM invoice
GROUP BY billing_country
ORDER BY revenue DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- PART 2: JOINS
-- ---------------------------------------------------------------------

-- Q3. Which genres sell most?
--     Three tables: what was sold -> which track -> which genre.
SELECT g.name                                            AS genre,
       SUM(il.quantity)::int                             AS units_sold,
       ROUND((100 * SUM(il.quantity) / SUM(SUM(il.quantity)) OVER ())::numeric, 1)
                                                         AS unit_share_pct
FROM invoice_line il
JOIN track t ON t.track_id = il.track_id
JOIN genre g ON g.genre_id = t.genre_id
GROUP BY g.name
ORDER BY units_sold DESC
LIMIT 10;


-- Q4. Which artists earn the most?
SELECT ar.name                                           AS artist,
       SUM(il.quantity)::int                             AS units_sold,
       ROUND(SUM(il.unit_price * il.quantity)::numeric, 2) AS revenue
FROM invoice_line il
JOIN track  t  ON t.track_id   = il.track_id
JOIN album  al ON al.album_id  = t.album_id
JOIN artist ar ON ar.artist_id = al.artist_id
GROUP BY ar.artist_id, ar.name
ORDER BY revenue DESC, artist
LIMIT 10;


-- Q5. How do the sales support agents compare?
--     Revenue per customer is the fairer measure, because the agents do
--     not look after the same number of customers.
SELECT TRIM(e.first_name) || ' ' || TRIM(e.last_name)    AS agent,
       COUNT(DISTINCT c.customer_id)                     AS customers,
       ROUND(SUM(i.total)::numeric, 2)                   AS revenue,
       ROUND((SUM(i.total) / COUNT(DISTINCT c.customer_id))::numeric, 2)
                                                         AS revenue_per_customer
FROM employee e
JOIN customer c ON c.support_rep_id = e.employee_id::int
JOIN invoice  i ON i.customer_id    = c.customer_id
GROUP BY e.employee_id, e.first_name, e.last_name
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- PART 3: SUBQUERIES
-- ---------------------------------------------------------------------

-- Q6. Which customers spend more than the average customer?
--     The inner query first works out each customer's total, and the
--     outer HAVING keeps only those above the average of those totals.
SELECT TRIM(c.first_name) || ' ' || TRIM(c.last_name)    AS customer,
       c.country,
       ROUND(SUM(i.total)::numeric, 2)                   AS total_spent
FROM customer c
JOIN invoice  i ON i.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name, c.country
HAVING SUM(i.total) > (SELECT AVG(customer_total)
                       FROM (SELECT SUM(total) AS customer_total
                             FROM invoice
                             GROUP BY customer_id) AS per_customer)
ORDER BY total_spent DESC, customer;


-- Q7. How much of the catalogue has never sold?
--     NOT EXISTS checks, track by track, that no invoice line exists.
SELECT COUNT(*)                                          AS tracks_in_catalogue,
       COUNT(*) FILTER (WHERE never_sold)                AS tracks_never_sold,
       ROUND(100.0 * COUNT(*) FILTER (WHERE never_sold) / COUNT(*), 1)
                                                         AS never_sold_pct
FROM (SELECT t.track_id,
             NOT EXISTS (SELECT 1
                         FROM invoice_line il
                         WHERE il.track_id = t.track_id) AS never_sold
      FROM track t) AS catalogue;


-- ---------------------------------------------------------------------
-- PART 4: COMMON TABLE EXPRESSIONS (CTEs) AND WINDOW FUNCTIONS
-- ---------------------------------------------------------------------

-- Q8. Who is the top customer in each country?
--     RANK() restarts at 1 for every country and keeps ties.
WITH customer_spend AS (
    SELECT c.country,
           TRIM(c.first_name) || ' ' || TRIM(c.last_name) AS customer,
           SUM(i.total)                                   AS total_spent
    FROM customer c
    JOIN invoice  i ON i.customer_id = c.customer_id
    GROUP BY c.customer_id, c.first_name, c.last_name, c.country
),
ranked AS (
    SELECT *,
           RANK() OVER (PARTITION BY country
                        ORDER BY ROUND(total_spent::numeric, 2) DESC) AS country_rank
    FROM customer_spend
)
SELECT country, customer, ROUND(total_spent::numeric, 2) AS total_spent
FROM ranked
WHERE country_rank = 1
ORDER BY total_spent DESC, country;


-- Q9. What is the favourite genre in each country?
WITH genre_sales AS (
    SELECT i.billing_country                             AS country,
           g.name                                        AS genre,
           SUM(il.quantity)                              AS units,
           RANK() OVER (PARTITION BY i.billing_country
                        ORDER BY SUM(il.quantity) DESC)  AS genre_rank
    FROM invoice i
    JOIN invoice_line il ON il.invoice_id = i.invoice_id
    JOIN track        t  ON t.track_id    = il.track_id
    JOIN genre        g  ON g.genre_id    = t.genre_id
    GROUP BY i.billing_country, g.name
)
SELECT country, genre, units::int AS units
FROM genre_sales
WHERE genre_rank = 1
ORDER BY country, genre;


-- Q10. How has revenue moved year by year?
--      LAG() brings the previous year's revenue onto the current row.
WITH yearly AS (
    SELECT EXTRACT(YEAR FROM invoice_date)::int          AS year,
           COUNT(*)                                      AS invoices,
           COUNT(DISTINCT customer_id)                   AS active_customers,
           SUM(total)                                    AS revenue
    FROM invoice
    GROUP BY 1
)
SELECT year,
       invoices,
       active_customers,
       ROUND(revenue::numeric, 2)                        AS revenue,
       ROUND((100 * (revenue / LAG(revenue) OVER (ORDER BY year) - 1))::numeric, 1)
                                                         AS growth_pct,
       ROUND(SUM(revenue) OVER (ORDER BY year)::numeric, 2)
                                                         AS running_total
FROM yearly
ORDER BY year;


-- Q11. How dependent is the store on its biggest customers?
--      NTILE(5) splits customers into five equal-sized groups by spend.
WITH customer_spend AS (
    SELECT customer_id, SUM(total) AS total_spent
    FROM invoice
    GROUP BY customer_id
),
tiers AS (
    SELECT *, NTILE(5) OVER (ORDER BY total_spent DESC) AS tier
    FROM customer_spend
)
SELECT tier,
       COUNT(*)                                          AS customers,
       ROUND(SUM(total_spent)::numeric, 2)               AS revenue,
       ROUND((100 * SUM(total_spent) / SUM(SUM(total_spent)) OVER ())::numeric, 1)
                                                         AS revenue_share_pct
FROM tiers
GROUP BY tier
ORDER BY tier;


-- Q12. How many customers come back the following year?
--      The CTE is joined to itself: the same customer, one year later.
--      LEFT JOIN keeps customers who did not return, so they still count.
WITH active AS (
    SELECT DISTINCT customer_id,
           EXTRACT(YEAR FROM invoice_date)::int          AS year
    FROM invoice
)
SELECT this_year.year,
       COUNT(*)                                          AS active_customers,
       COUNT(next_year.customer_id)                      AS returned_next_year,
       ROUND(100.0 * COUNT(next_year.customer_id) / COUNT(*), 1)
                                                         AS retention_pct
FROM active this_year
LEFT JOIN active next_year
       ON next_year.customer_id = this_year.customer_id
      AND next_year.year        = this_year.year + 1
WHERE this_year.year < (SELECT MAX(year) FROM active)
GROUP BY this_year.year
ORDER BY this_year.year;
