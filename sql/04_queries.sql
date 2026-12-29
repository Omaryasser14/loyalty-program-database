-- Example queries. Changes are rolled back, so this file can be run repeatedly.
USE loyalty_db;

-- ---------- CRUD ----------
START TRANSACTION;

INSERT INTO customer (first_name, last_name, email, password_hash, date_of_birth)
VALUES ('Dina', 'Helmy', 'dina.helmy@example.com', CONCAT('$2b$12$', REPEAT('x', 53)), '1996-03-14');

SELECT * FROM v_customer_summary WHERE customer_id = 1;

UPDATE customer SET phone = '+20-555-9999' WHERE customer_id = 3;

-- Soft delete: keeps the purchase history
UPDATE customer SET is_active = FALSE WHERE customer_id = 19;

ROLLBACK;

-- ---------- Joins ----------

-- Itemised purchase history (five tables)
SELECT pu.purchase_id, CONCAT(c.first_name, ' ', c.last_name) AS customer_name, t.tier_name AS current_tier,
       pu.purchase_date, p.product_name, i.quantity, i.unit_price, i.subtotal
FROM   purchase_item i
JOIN   purchase pu       ON pu.purchase_id = i.purchase_id
JOIN   customer c        ON c.customer_id  = pu.customer_id
JOIN   membership_tier t ON t.tier_id      = c.tier_id
JOIN   product p         ON p.product_id   = i.product_id
ORDER  BY pu.purchase_date DESC, pu.purchase_id, p.product_name;

-- Active offers that customers have not used, and whether they can afford them
SELECT s.full_name, s.tier_name, o.offer_name, o.points_cost, s.points_balance,
       IF(s.points_balance >= o.points_cost, 'yes', 'no') AS can_afford
FROM   customer_offer co
JOIN   offer o              ON o.offer_id    = co.offer_id
JOIN   v_customer_summary s ON s.customer_id = co.customer_id
WHERE  NOT co.is_redeemed
  AND  s.is_active
  AND  CURRENT_DATE BETWEEN o.start_date AND o.end_date
ORDER  BY s.full_name, o.offer_name;

-- ---------- Aggregates ----------

-- Customer dashboard
SELECT * FROM v_customer_summary ORDER BY points_balance DESC;

-- Monthly revenue and points issued
SELECT DATE_FORMAT(purchase_date, '%Y-%m') AS month, COUNT(*) AS purchases,
       SUM(total_amount) AS revenue, SUM(points_earned) AS points_issued
FROM   purchase
GROUP  BY month
ORDER  BY month;

-- Sales by category, before tier discounts
SELECT p.category, COUNT(DISTINCT i.purchase_id) AS orders, SUM(i.quantity) AS units, SUM(i.subtotal) AS gross_sales
FROM   purchase_item i JOIN product p ON p.product_id = i.product_id
GROUP  BY p.category
ORDER  BY gross_sales DESC;

-- ---------- Subqueries ----------

-- Customers who spend more than the average customer with a purchase
SELECT full_name, lifetime_spend
FROM   v_customer_summary
WHERE  lifetime_spend > (SELECT AVG(lifetime_spend) FROM v_customer_summary WHERE total_purchases > 0)
ORDER  BY lifetime_spend DESC;

-- Points still needed to reach the next tier (correlated subquery)
SELECT full_name, tier_name, earned, next_threshold, next_threshold - earned AS points_needed
FROM (SELECT CONCAT(c.first_name, ' ', c.last_name) AS full_name, t.tier_name,
             (SELECT COALESCE(SUM(l.points), 0) FROM points_ledger l
              WHERE l.customer_id = c.customer_id AND l.transaction_type IN ('EARN', 'ADJUST')) AS earned,
             (SELECT MIN(n.min_points_required) FROM membership_tier n
              WHERE n.min_points_required > t.min_points_required) AS next_threshold
      FROM customer c JOIN membership_tier t ON t.tier_id = c.tier_id) x
WHERE  next_threshold IS NOT NULL
ORDER  BY points_needed;

-- ---------- Window functions ----------

-- Running points balance: the full audit trail for one customer
SELECT ledger_id, created_at, transaction_type, points,
       SUM(points) OVER (ORDER BY created_at, ledger_id) AS running_balance, notes
FROM   points_ledger
WHERE  customer_id = 2
ORDER  BY created_at, ledger_id;

-- Best customer in each tier by spend
SELECT tier_name, full_name, lifetime_spend
FROM  (SELECT s.*, RANK() OVER (PARTITION BY tier_name ORDER BY lifetime_spend DESC) AS position_in_tier
       FROM v_customer_summary s) ranked
WHERE  position_in_tier = 1
ORDER  BY lifetime_spend DESC;
