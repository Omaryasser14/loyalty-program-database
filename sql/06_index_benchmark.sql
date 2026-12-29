-- Measures two indexes on 200,000 generated rows, in a separate database that
-- is dropped at the end. An INVISIBLE index is ignored by the optimiser, which
-- gives a true "before" plan without removing the index.
DROP DATABASE IF EXISTS loyalty_benchmark;
CREATE DATABASE loyalty_benchmark;
USE loyalty_benchmark;

CREATE TABLE points_ledger LIKE loyalty_db.points_ledger;
CREATE TABLE purchase      LIKE loyalty_db.purchase;
SET SESSION time_zone = '+00:00';  -- avoids missing hours at daylight-saving changes
SET SESSION cte_max_recursion_depth = 200000;

INSERT INTO purchase (customer_id, purchase_date, total_amount, points_earned)
WITH RECURSIVE n AS (SELECT 1 AS i UNION ALL SELECT i + 1 FROM n WHERE i < 200000)
SELECT 1 + i % 5000, '2023-01-01' + INTERVAL i * 7 MINUTE, 10 + i % 500, 100 + i % 5000 FROM n;

INSERT INTO points_ledger (customer_id, transaction_type, points, purchase_id)
SELECT customer_id, 'EARN', points_earned, purchase_id FROM purchase;

ANALYZE TABLE purchase, points_ledger;

-- 1. Points balance of one customer
ALTER TABLE points_ledger ALTER INDEX idx_ledger_customer_points INVISIBLE;
EXPLAIN         SELECT SUM(points) FROM points_ledger WHERE customer_id = 42;
EXPLAIN ANALYZE SELECT SUM(points) FROM points_ledger WHERE customer_id = 42;
ALTER TABLE points_ledger ALTER INDEX idx_ledger_customer_points VISIBLE;
EXPLAIN         SELECT SUM(points) FROM points_ledger WHERE customer_id = 42;
EXPLAIN ANALYZE SELECT SUM(points) FROM points_ledger WHERE customer_id = 42;

-- 2. Revenue for one week
ALTER TABLE purchase ALTER INDEX idx_purchase_date INVISIBLE;
EXPLAIN         SELECT SUM(total_amount) FROM purchase WHERE purchase_date >= '2024-03-01' AND purchase_date < '2024-03-08';
EXPLAIN ANALYZE SELECT SUM(total_amount) FROM purchase WHERE purchase_date >= '2024-03-01' AND purchase_date < '2024-03-08';
ALTER TABLE purchase ALTER INDEX idx_purchase_date VISIBLE;
EXPLAIN         SELECT SUM(total_amount) FROM purchase WHERE purchase_date >= '2024-03-01' AND purchase_date < '2024-03-08';
EXPLAIN ANALYZE SELECT SUM(total_amount) FROM purchase WHERE purchase_date >= '2024-03-01' AND purchase_date < '2024-03-08';

DROP DATABASE loyalty_benchmark;
