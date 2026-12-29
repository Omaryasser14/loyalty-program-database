-- Triggers, stored procedures and views
USE loyalty_db;

DELIMITER //

-- ---------- Data rules that a CHECK constraint cannot express ----------

CREATE TRIGGER trg_customer_dob_insert BEFORE INSERT ON customer FOR EACH ROW
BEGIN
    IF NEW.date_of_birth >= CURRENT_DATE THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Date of birth must be in the past.';
    END IF;
END //

CREATE TRIGGER trg_customer_dob_update BEFORE UPDATE ON customer FOR EACH ROW
BEGIN
    IF NEW.date_of_birth >= CURRENT_DATE THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Date of birth must be in the past.';
    END IF;
END //

-- A customer may only be given offers that their tier qualifies for
CREATE TRIGGER trg_offer_tier_check BEFORE INSERT ON customer_offer FOR EACH ROW
BEGIN
    IF (SELECT t.min_points_required
        FROM customer c JOIN membership_tier t ON t.tier_id = c.tier_id
        WHERE c.customer_id = NEW.customer_id)
     < (SELECT t.min_points_required
        FROM offer o JOIN membership_tier t ON t.tier_id = o.min_tier_id
        WHERE o.offer_id = NEW.offer_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer tier is too low for this offer.';
    END IF;
END //

-- ---------- The ledger is append-only ----------

CREATE TRIGGER trg_ledger_no_update BEFORE UPDATE ON points_ledger FOR EACH ROW
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The points ledger is append-only.' //

CREATE TRIGGER trg_ledger_no_delete BEFORE DELETE ON points_ledger FOR EACH ROW
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The points ledger is append-only.' //

-- ---------- Automatic tier promotion ----------
-- Tiers depend on points earned, not on the balance, so spending points never
-- delays a promotion. Tiers only go up; demotion is not implemented.
CREATE TRIGGER trg_auto_upgrade_tier AFTER INSERT ON points_ledger FOR EACH ROW
BEGIN
    DECLARE v_earned INT;

    IF NEW.transaction_type IN ('EARN', 'ADJUST') THEN
        SELECT SUM(points) INTO v_earned
        FROM   points_ledger
        WHERE  customer_id = NEW.customer_id
          AND  transaction_type IN ('EARN', 'ADJUST');

        UPDATE customer c
        JOIN   membership_tier old_tier ON old_tier.tier_id = c.tier_id
        JOIN   membership_tier new_tier
               ON  new_tier.min_points_required <= v_earned
               AND new_tier.min_points_required > old_tier.min_points_required
        LEFT JOIN membership_tier higher
               ON  higher.min_points_required <= v_earned
               AND higher.min_points_required > new_tier.min_points_required
        SET    c.tier_id = new_tier.tier_id
        WHERE  c.customer_id = NEW.customer_id
          AND  higher.tier_id IS NULL;
    END IF;
END //

-- ---------- record_purchase ----------
-- Records a checkout and credits its points in one transaction. Prices, tier
-- discount and points all come from the database, never from the caller.
-- Usage: CALL record_purchase(3, '[{"product_id": 11, "quantity": 2}]', @id);
CREATE PROCEDURE record_purchase(
    IN  p_customer_id INT,
    IN  p_items       JSON,
    OUT p_purchase_id INT
)
BEGIN
    DECLARE v_active     BOOLEAN;
    DECLARE v_discount   DECIMAL(5,2);
    DECLARE v_multiplier DECIMAL(4,2);
    DECLARE v_lines      INT;
    DECLARE v_valid      INT;
    DECLARE v_points     INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Lock the customer row so concurrent calls for one customer run in turn
    SELECT c.is_active, t.discount_percentage, t.points_multiplier
    INTO   v_active, v_discount, v_multiplier
    FROM   customer c JOIN membership_tier t ON t.tier_id = c.tier_id
    WHERE  c.customer_id = p_customer_id
    FOR UPDATE OF c;

    IF v_active IS NOT TRUE THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer not found or inactive.';
    END IF;

    SELECT COUNT(*),
           COALESCE(SUM(p.product_id IS NOT NULL AND i.quantity > 0 AND i.quantity = FLOOR(i.quantity)), 0)
    INTO   v_lines, v_valid
    FROM   JSON_TABLE(p_items, '$[*]' COLUMNS (
               product_id INT           PATH '$.product_id',
               quantity   DECIMAL(10,2) PATH '$.quantity')) i
    LEFT JOIN product p ON p.product_id = i.product_id AND p.is_available;

    IF v_lines = 0 OR v_valid < v_lines THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Every item needs an available product and a positive whole quantity.';
    END IF;

    INSERT INTO purchase (customer_id, discount_percentage, total_amount)
    VALUES (p_customer_id, v_discount, 0);
    SET p_purchase_id = LAST_INSERT_ID();

    INSERT INTO purchase_item (purchase_id, product_id, quantity, unit_price)
    SELECT p_purchase_id, p.product_id, SUM(i.quantity), p.price
    FROM   JSON_TABLE(p_items, '$[*]' COLUMNS (
               product_id INT PATH '$.product_id',
               quantity   INT PATH '$.quantity')) i
    JOIN   product p ON p.product_id = i.product_id
    GROUP  BY p.product_id, p.price;

    UPDATE purchase pu
    JOIN  (SELECT SUM(i.subtotal) AS gross,
                  SUM(i.subtotal * p.points_per_dollar) AS base_points
           FROM   purchase_item i JOIN product p ON p.product_id = i.product_id
           WHERE  i.purchase_id = p_purchase_id) x
    SET    pu.total_amount  = ROUND(x.gross * (1 - v_discount / 100), 2),
           pu.points_earned = FLOOR(x.base_points * (1 - v_discount / 100) * v_multiplier)
    WHERE  pu.purchase_id = p_purchase_id;

    SELECT points_earned INTO v_points FROM purchase WHERE purchase_id = p_purchase_id;

    IF v_points > 0 THEN
        INSERT INTO points_ledger (customer_id, transaction_type, points, purchase_id, notes)
        VALUES (p_customer_id, 'EARN', v_points, p_purchase_id,
                CONCAT('Earned on purchase #', p_purchase_id));
    END IF;

    COMMIT;
END //

-- ---------- redeem_points ----------
-- Spends points on an offer that was assigned to the customer.
-- Usage: CALL redeem_points(customer_id, offer_id);
CREATE PROCEDURE redeem_points(
    IN p_customer_id INT,
    IN p_offer_id    INT
)
BEGIN
    DECLARE v_active   BOOLEAN;
    DECLARE v_co_id    INT;
    DECLARE v_redeemed BOOLEAN;
    DECLARE v_current  BOOLEAN;
    DECLARE v_cost     INT;
    DECLARE v_balance  INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Lock the customer row: a second redemption waits here, then sees the
    -- balance and offer state left by the first one
    SELECT is_active INTO v_active
    FROM   customer
    WHERE  customer_id = p_customer_id
    FOR UPDATE;

    IF v_active IS NOT TRUE THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer not found or inactive.';
    END IF;

    SELECT co.customer_offer_id, co.is_redeemed, o.points_cost,
           CURRENT_DATE BETWEEN o.start_date AND o.end_date
    INTO   v_co_id, v_redeemed, v_cost, v_current
    FROM   customer_offer co JOIN offer o ON o.offer_id = co.offer_id
    WHERE  co.customer_id = p_customer_id
      AND  co.offer_id    = p_offer_id
    FOR UPDATE OF co;

    IF v_co_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This offer is not assigned to the customer.';
    ELSEIF v_redeemed THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This offer has already been redeemed.';
    ELSEIF NOT v_current THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This offer is not currently active.';
    END IF;

    SELECT COALESCE(SUM(points), 0) INTO v_balance
    FROM   points_ledger
    WHERE  customer_id = p_customer_id
    FOR UPDATE;

    IF v_balance < v_cost THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient points for this offer.';
    END IF;

    INSERT INTO points_ledger (customer_id, transaction_type, points, customer_offer_id, notes)
    VALUES (p_customer_id, 'REDEEM', -v_cost, v_co_id, CONCAT('Redeemed offer #', p_offer_id));

    UPDATE customer_offer SET redeemed_date = CURRENT_DATE WHERE customer_offer_id = v_co_id;

    COMMIT;
END //

DELIMITER ;

-- ---------- Customer dashboard ----------
-- Each table is summed on its own before joining. Joining the ledger and the
-- purchases directly would multiply their rows and inflate both totals.
CREATE VIEW v_customer_summary AS
SELECT c.customer_id,
       CONCAT(c.first_name, ' ', c.last_name) AS full_name,
       t.tier_name,
       c.is_active,
       COALESCE(l.balance, 0)   AS points_balance,
       COALESCE(p.purchases, 0) AS total_purchases,
       COALESCE(p.spend, 0)     AS lifetime_spend
FROM   customer c
JOIN   membership_tier t ON t.tier_id = c.tier_id
LEFT JOIN (SELECT customer_id, SUM(points) AS balance
           FROM points_ledger GROUP BY customer_id) l ON l.customer_id = c.customer_id
LEFT JOIN (SELECT customer_id, COUNT(*) AS purchases, SUM(total_amount) AS spend
           FROM purchase GROUP BY customer_id) p ON p.customer_id = c.customer_id;
