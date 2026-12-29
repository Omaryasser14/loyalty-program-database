-- Customer Loyalty Program: tables, constraints and indexes (MySQL 8.0.18+)
-- WARNING: drops loyalty_db if it exists.

DROP DATABASE IF EXISTS loyalty_db;
CREATE DATABASE loyalty_db CHARACTER SET utf8mb4;
USE loyalty_db;

CREATE TABLE membership_tier (
    tier_id             INT          AUTO_INCREMENT PRIMARY KEY,
    tier_name           VARCHAR(20)  NOT NULL UNIQUE,
    min_points_required INT          NOT NULL UNIQUE,
    discount_percentage DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    points_multiplier   DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    CONSTRAINT chk_tier_points     CHECK (min_points_required >= 0),
    CONSTRAINT chk_tier_discount   CHECK (discount_percentage BETWEEN 0 AND 100),
    CONSTRAINT chk_tier_multiplier CHECK (points_multiplier >= 1)
);

-- "Date of birth is in the past" is enforced by a trigger in 02_routines.sql,
-- because MySQL does not allow CURRENT_DATE in a CHECK constraint (error 3814).
CREATE TABLE customer (
    customer_id       INT          AUTO_INCREMENT PRIMARY KEY,
    first_name        VARCHAR(50)  NOT NULL,
    last_name         VARCHAR(50)  NOT NULL,
    email             VARCHAR(100) NOT NULL UNIQUE,
    password_hash     CHAR(60)     NOT NULL,
    phone             VARCHAR(20),
    date_of_birth     DATE,
    registration_date DATE         NOT NULL DEFAULT (CURRENT_DATE),
    tier_id           INT          NOT NULL DEFAULT 1,
    is_active         BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_customer_tier FOREIGN KEY (tier_id) REFERENCES membership_tier (tier_id),
    CONSTRAINT chk_email_format CHECK (email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$'),
    -- Rejects plaintext passwords: a bcrypt hash is always 60 characters
    CONSTRAINT chk_bcrypt_hash  CHECK (password_hash REGEXP '^\\$2[aby]\\$[0-9]{2}\\$.{53}$')
);

CREATE TABLE product (
    product_id        INT           AUTO_INCREMENT PRIMARY KEY,
    product_name      VARCHAR(100)  NOT NULL,
    category          VARCHAR(50)   NOT NULL,
    price             DECIMAL(10,2) NOT NULL,
    points_per_dollar INT           NOT NULL DEFAULT 10,
    is_available      BOOLEAN       NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_price_positive CHECK (price > 0),
    CONSTRAINT chk_points_rate    CHECK (points_per_dollar >= 0)
);

-- total_amount, points_earned and discount_percentage are snapshots taken at
-- checkout, so later price or tier changes never rewrite history.
CREATE TABLE purchase (
    purchase_id         INT           AUTO_INCREMENT PRIMARY KEY,
    customer_id         INT           NOT NULL,
    purchase_date       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    discount_percentage DECIMAL(5,2)  NOT NULL DEFAULT 0.00,
    total_amount        DECIMAL(10,2) NOT NULL,
    points_earned       INT           NOT NULL DEFAULT 0,
    CONSTRAINT fk_purchase_customer  FOREIGN KEY (customer_id) REFERENCES customer (customer_id),
    CONSTRAINT chk_total_nonneg      CHECK (total_amount >= 0),
    CONSTRAINT chk_earned_nonneg     CHECK (points_earned >= 0),
    CONSTRAINT chk_purchase_discount CHECK (discount_percentage BETWEEN 0 AND 100),
    INDEX idx_purchase_customer_date (customer_id, purchase_date),
    INDEX idx_purchase_date (purchase_date)
);

CREATE TABLE purchase_item (
    item_id     INT           AUTO_INCREMENT PRIMARY KEY,
    purchase_id INT           NOT NULL,
    product_id  INT           NOT NULL,
    quantity    INT           NOT NULL,
    unit_price  DECIMAL(10,2) NOT NULL,
    subtotal    DECIMAL(10,2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    CONSTRAINT uq_purchase_product UNIQUE (purchase_id, product_id),
    CONSTRAINT fk_item_purchase    FOREIGN KEY (purchase_id) REFERENCES purchase (purchase_id) ON DELETE CASCADE,
    CONSTRAINT fk_item_product     FOREIGN KEY (product_id)  REFERENCES product (product_id),
    CONSTRAINT chk_qty_positive    CHECK (quantity > 0),
    CONSTRAINT chk_price_nonneg    CHECK (unit_price >= 0)
);

-- points_cost lives here so the caller of redeem_points cannot choose the price
CREATE TABLE offer (
    offer_id       INT          AUTO_INCREMENT PRIMARY KEY,
    offer_name     VARCHAR(100) NOT NULL,
    description    TEXT,
    discount_type  VARCHAR(20)  NOT NULL,
    discount_value DECIMAL(8,2) NOT NULL,
    points_cost    INT          NOT NULL,
    start_date     DATE         NOT NULL,
    end_date       DATE         NOT NULL,
    min_tier_id    INT          NOT NULL DEFAULT 1,
    CONSTRAINT fk_offer_tier     FOREIGN KEY (min_tier_id) REFERENCES membership_tier (tier_id),
    CONSTRAINT chk_discount_type CHECK (discount_type IN ('PERCENTAGE', 'FIXED_AMOUNT', 'FREE_ITEM')),
    CONSTRAINT chk_discount_pos  CHECK (discount_value > 0),
    CONSTRAINT chk_discount_pct  CHECK (discount_type <> 'PERCENTAGE' OR discount_value <= 100),
    CONSTRAINT chk_points_cost   CHECK (points_cost > 0),
    CONSTRAINT chk_offer_dates   CHECK (end_date >= start_date)
);

-- Junction table for the M:N relationship between customer and offer.
-- is_redeemed is derived from redeemed_date, so the two can never disagree.
CREATE TABLE customer_offer (
    customer_offer_id INT     AUTO_INCREMENT PRIMARY KEY,
    customer_id       INT     NOT NULL,
    offer_id          INT     NOT NULL,
    assigned_date     DATE    NOT NULL DEFAULT (CURRENT_DATE),
    redeemed_date     DATE,
    is_redeemed       BOOLEAN GENERATED ALWAYS AS (redeemed_date IS NOT NULL) STORED,
    CONSTRAINT uq_customer_offer UNIQUE (customer_id, offer_id),
    CONSTRAINT fk_co_customer    FOREIGN KEY (customer_id) REFERENCES customer (customer_id),
    CONSTRAINT fk_co_offer       FOREIGN KEY (offer_id)    REFERENCES offer (offer_id),
    CONSTRAINT chk_redeem_date   CHECK (redeemed_date >= assigned_date)
);

-- Append-only audit log: positive = credit, negative = debit. The balance is
-- always SUM(points). The UNIQUE keys stop a purchase being credited twice or
-- an offer being charged twice.
CREATE TABLE points_ledger (
    ledger_id         INT          AUTO_INCREMENT PRIMARY KEY,
    customer_id       INT          NOT NULL,
    transaction_type  VARCHAR(10)  NOT NULL,
    points            INT          NOT NULL,
    purchase_id       INT          UNIQUE,
    customer_offer_id INT          UNIQUE,
    created_at        TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes             VARCHAR(200),
    CONSTRAINT fk_ledger_customer FOREIGN KEY (customer_id)       REFERENCES customer (customer_id),
    CONSTRAINT fk_ledger_purchase FOREIGN KEY (purchase_id)       REFERENCES purchase (purchase_id),
    CONSTRAINT fk_ledger_offer    FOREIGN KEY (customer_offer_id) REFERENCES customer_offer (customer_offer_id),
    CONSTRAINT chk_ledger_entry CHECK (
           (transaction_type = 'EARN'   AND points > 0  AND purchase_id IS NOT NULL AND customer_offer_id IS NULL)
        OR (transaction_type = 'REDEEM' AND points < 0  AND purchase_id IS NULL     AND customer_offer_id IS NOT NULL)
        OR (transaction_type = 'EXPIRE' AND points < 0  AND purchase_id IS NULL     AND customer_offer_id IS NULL)
        OR (transaction_type = 'ADJUST' AND points <> 0 AND purchase_id IS NULL     AND customer_offer_id IS NULL)),
    -- Covers balance and tier calculations without reading the table rows
    INDEX idx_ledger_customer_points (customer_id, transaction_type, points)
);
