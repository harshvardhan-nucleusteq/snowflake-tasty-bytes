-- ============================================================================
-- Snowflake Training: SQL Fundamentals & Tasty Bytes Dev Setup
-- Author: Harsh Vardhan
-- Date: 2026-12-29
-- ============================================================================

-- 1. Environment & Medallion Schema Setup
CREATE OR REPLACE DATABASE tasty_bytes_dev;
USE DATABASE tasty_bytes_dev;

CREATE SCHEMA IF NOT EXISTS RAW;
CREATE SCHEMA IF NOT EXISTS STAGING;
CREATE SCHEMA IF NOT EXISTS ANALYTICS;

USE SCHEMA RAW;

-- 2. Create Demo Tables
CREATE OR REPLACE TABLE trucks_demo AS
SELECT * FROM VALUES
    (101, 'Indore'),
    (102, 'Bhopal')
AS t(truck_id, city);

CREATE OR REPLACE TABLE orders_demo AS
SELECT * FROM VALUES
    (1, 101, '2026-12-24 10:00:00'::TIMESTAMP, 250.00::NUMBER(10,2)),
    (1, 101, '2026-12-24 10:05:00'::TIMESTAMP, 250.00::NUMBER(10,2)),
    (2, 101, '2026-12-24 12:00:00'::TIMESTAMP, 400.00::NUMBER(10,2)),
    (3, 102, '2026-12-24 13:00:00'::TIMESTAMP, NULL::NUMBER(10,2))
AS o(order_id, truck_id, order_ts, amount);

-- 3. Synthetic Data Generation (500 rows)
SELECT
    SEQ4() + 1 AS order_id,
    CASE WHEN MOD(SEQ4(), 2) = 0 THEN 101 ELSE 102 END AS truck_id,
    DATEADD('minute', SEQ4(), '2026-12-24 00:00:00'::TIMESTAMP) AS order_ts,
    UNIFORM(50, 1000, RANDOM()) AS amount
FROM TABLE(GENERATOR(ROWCOUNT => 500));

-- 4. LEFT JOIN: Enrich orders with city details
SELECT
    o.order_id,
    t.city,
    o.order_ts,
    o.amount
FROM RAW.orders_demo o
LEFT JOIN RAW.trucks_demo t
    ON o.truck_id = t.truck_id;

-- 5. CTE: Filter valid orders above average amount
WITH valid_orders AS (
    SELECT
        order_id,
        truck_id,
        order_ts,
        amount
    FROM RAW.orders_demo
    WHERE amount IS NOT NULL
)
SELECT *
FROM valid_orders
WHERE amount >= (SELECT AVG(amount) FROM valid_orders);

-- 6. Deduplication using QUALIFY & ROW_NUMBER()
SELECT *
FROM RAW.orders_demo
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY order_id
    ORDER BY order_ts DESC
) = 1;

-- 7. Window Function: Running total per truck (handling NULLs)
SELECT
    truck_id,
    order_id,
    order_ts,
    COALESCE(amount, 0) AS clean_amount,
    SUM(COALESCE(amount, 0)) OVER (
        PARTITION BY truck_id
        ORDER BY order_ts, order_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_total
FROM RAW.orders_demo;
