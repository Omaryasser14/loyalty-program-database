-- Rebuilds loyalty_db, runs every test, then rebuilds it again.
-- Run from the repository root:  mysql -u root -p -e "source tests/run_tests.sql"
SOURCE install.sql
USE loyalty_db;
CREATE TABLE test_result (id INT AUTO_INCREMENT PRIMARY KEY, test VARCHAR(100), outcome VARCHAR(4), detail VARCHAR(300));

DELIMITER //
-- Passes when the statement fails with a message that contains p_message
CREATE PROCEDURE expect_error(p_test VARCHAR(100), p_sql TEXT, p_message VARCHAR(200))
BEGIN
    DECLARE v_error TEXT DEFAULT 'no error raised';
    BEGIN
        DECLARE EXIT HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
        SET @statement = p_sql;
        PREPARE s FROM @statement;
        EXECUTE s;
    END;
    INSERT INTO test_result (test, outcome, detail)
    VALUES (p_test, IF(LOCATE(p_message, v_error) > 0, 'PASS', 'FAIL'), LEFT(v_error, 300));
END //
CREATE PROCEDURE expect_equal(p_test VARCHAR(100), p_actual VARCHAR(100), p_expected VARCHAR(100))
    INSERT INTO test_result (test, outcome, detail)
    VALUES (p_test, IF(p_actual <=> p_expected, 'PASS', 'FAIL'), CONCAT('got ', COALESCE(p_actual, 'NULL'), ', expected ', p_expected)) //
DELIMITER ;

SELECT COUNT(*) INTO @ledger_rows FROM points_ledger;

-- Rejected input
CALL expect_error('Future date of birth', 'UPDATE customer SET date_of_birth = CURRENT_DATE + INTERVAL 1 DAY WHERE customer_id = 1', 'must be in the past');
CALL expect_error('Plaintext password', 'UPDATE customer SET password_hash = "secret123" WHERE customer_id = 1', 'chk_bcrypt_hash');
CALL expect_error('Invalid email', 'UPDATE customer SET email = "nope" WHERE customer_id = 1', 'chk_email_format');
CALL expect_error('Duplicate email', 'UPDATE customer SET email = "mona.ramzy@example.com" WHERE customer_id = 1', 'Duplicate entry');
CALL expect_error('Negative price', 'INSERT INTO product (product_name, category, price) VALUES ("x", "y", -50)', 'chk_price_positive');
CALL expect_error('Delete customer with history', 'DELETE FROM customer WHERE customer_id = 1', 'foreign key constraint fails');
CALL expect_error('Silver customer, Platinum offer', 'INSERT INTO customer_offer (customer_id, offer_id) VALUES (4, 3)', 'tier is too low');
CALL expect_error('Same offer assigned twice', 'INSERT INTO customer_offer (customer_id, offer_id) VALUES (1, 1)', 'Duplicate entry');

-- Ledger protection
CALL expect_error('Edit ledger', 'UPDATE points_ledger SET points = 999999 WHERE ledger_id = 1', 'append-only');
CALL expect_error('Delete from ledger', 'DELETE FROM points_ledger WHERE ledger_id = 1', 'append-only');
CALL expect_error('Credit a purchase twice', 'INSERT INTO points_ledger (customer_id, transaction_type, points, purchase_id) VALUES (1, "EARN", 5, 1)', 'Duplicate entry');
CALL expect_error('Positive redemption', 'INSERT INTO points_ledger (customer_id, transaction_type, points, customer_offer_id) VALUES (1, "REDEEM", 5, 1)', 'chk_ledger_entry');

-- redeem_points
CALL expect_error('Redeem unassigned offer', 'CALL redeem_points(3, 1)', 'not assigned');
CALL expect_error('Redeem offer twice', 'CALL redeem_points(2, 1)', 'already been redeemed');
CALL expect_error('Redeem expired offer', 'CALL redeem_points(6, 4)', 'not currently active');
CALL expect_error('Redeem as unknown customer', 'CALL redeem_points(999, 1)', 'not found or inactive');
UPDATE offer SET points_cost = 1000 WHERE offer_id = 1;
CALL expect_error('Redeem without enough points', 'CALL redeem_points(15, 1)', 'Insufficient points');
UPDATE offer SET points_cost = 100 WHERE offer_id = 1;

-- record_purchase
CALL expect_error('Buy nothing', 'CALL record_purchase(1, "[]", @x)', 'Every item needs');
CALL expect_error('Buy unknown product', 'CALL record_purchase(1, ''[{"product_id": 999, "quantity": 1}]'', @x)', 'Every item needs');
CALL expect_error('Buy a negative quantity', 'CALL record_purchase(1, ''[{"product_id": 1, "quantity": -1}]'', @x)', 'Every item needs');
CALL expect_error('Buy half an item', 'CALL record_purchase(1, ''[{"product_id": 1, "quantity": 0.5}]'', @x)', 'Every item needs');
CALL expect_error('Buy with a missing quantity', 'CALL record_purchase(1, ''[{"product_id": 1}]'', @x)', 'Every item needs');
UPDATE customer SET is_active = FALSE WHERE customer_id = 19;
CALL expect_error('Buy as inactive customer', 'CALL record_purchase(19, ''[{"product_id": 1, "quantity": 1}]'', @x)', 'not found or inactive');

CALL expect_equal('Rejected calls wrote nothing to the ledger', (SELECT COUNT(*) FROM points_ledger), @ledger_rows);

-- Correct behaviour
CALL redeem_points(1, 1);
CALL expect_equal('Redemption debits the balance', (SELECT points_balance FROM v_customer_summary WHERE customer_id = 1), 67400);
CALL expect_equal('Redemption marks the offer', (SELECT is_redeemed FROM customer_offer WHERE customer_id = 1 AND offer_id = 1), 1);

-- Gold: (450 x 10 + 70 x 5) x 0.90 x 1.25 = 5456.25 points; (450 + 70) x 0.90 = 468.00
CALL expect_equal('Gold discount applied', (SELECT total_amount FROM purchase WHERE purchase_id = 22), 468.00);
CALL expect_equal('Gold multiplier applied', (SELECT points_earned FROM purchase WHERE purchase_id = 22), 5456);

CALL expect_equal('Customer 9 starts Silver', (SELECT tier_name FROM v_customer_summary WHERE customer_id = 9), 'Silver');
CALL record_purchase(9, '[{"product_id": 1, "quantity": 1}, {"product_id": 1, "quantity": 1}]', @id);
CALL expect_equal('Repeated product lines are merged', (SELECT quantity FROM purchase_item WHERE purchase_id = @id), 2);
CALL expect_equal('Earning points promotes to Gold', (SELECT tier_name FROM v_customer_summary WHERE customer_id = 9), 'Gold');
INSERT INTO points_ledger (customer_id, transaction_type, points, notes) VALUES (4, 'ADJUST', 20000, 'Goodwill');
CALL expect_equal('Promotion can skip a tier', (SELECT tier_name FROM v_customer_summary WHERE customer_id = 4), 'Platinum');

-- Consistency across the whole database
CALL expect_equal('Dashboard totals are not inflated',
    (SELECT CONCAT(SUM(points_balance), '/', SUM(lifetime_spend)) FROM v_customer_summary),
    (SELECT CONCAT((SELECT SUM(points) FROM points_ledger), '/', (SELECT SUM(total_amount) FROM purchase))));
CALL expect_equal('Purchase totals match their items',
    (SELECT COUNT(*) FROM purchase p JOIN (SELECT purchase_id, SUM(subtotal) AS gross FROM purchase_item GROUP BY purchase_id) i USING (purchase_id)
     WHERE p.total_amount <> ROUND(i.gross * (1 - p.discount_percentage / 100), 2)), 0);
CALL expect_equal('Every purchase has its points in the ledger',
    (SELECT COUNT(*) FROM purchase p LEFT JOIN points_ledger l USING (purchase_id) WHERE p.points_earned <> COALESCE(l.points, 0)), 0);
CALL expect_equal('Every redeemed offer has a debit',
    (SELECT COUNT(*) FROM customer_offer co LEFT JOIN points_ledger l USING (customer_offer_id) WHERE co.is_redeemed <> (l.ledger_id IS NOT NULL)), 0);

SELECT test, outcome, detail FROM test_result ORDER BY id;
SELECT SUM(outcome = 'PASS') AS passed, SUM(outcome = 'FAIL') AS failed FROM test_result;

-- The rebuild also removes the test table and procedures
SOURCE install.sql
