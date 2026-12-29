-- Least-privilege roles and users. Run once, as an administrator.
-- MySQL generates each password and prints it once: store it safely.
-- No password is kept in this file.
USE loyalty_db;

CREATE ROLE IF NOT EXISTS loyalty_app, loyalty_analyst;

-- Application: points and purchases change only through the procedures.
-- It cannot set tier_id or write to the ledger directly.
GRANT SELECT ON loyalty_db.* TO loyalty_app;
GRANT INSERT (first_name, last_name, email, password_hash, phone, date_of_birth),
      UPDATE (first_name, last_name, email, password_hash, phone, date_of_birth, is_active)
      ON loyalty_db.customer TO loyalty_app;
GRANT INSERT (customer_id, offer_id) ON loyalty_db.customer_offer TO loyalty_app;
GRANT EXECUTE ON PROCEDURE loyalty_db.record_purchase TO loyalty_app;
GRANT EXECUTE ON PROCEDURE loyalty_db.redeem_points   TO loyalty_app;

-- Analyst: read-only, with no access to emails, phones or password hashes
GRANT SELECT ON loyalty_db.membership_tier TO loyalty_analyst;
GRANT SELECT ON loyalty_db.product         TO loyalty_analyst;
GRANT SELECT ON loyalty_db.purchase        TO loyalty_analyst;
GRANT SELECT ON loyalty_db.purchase_item   TO loyalty_analyst;
GRANT SELECT ON loyalty_db.offer           TO loyalty_analyst;
GRANT SELECT ON loyalty_db.customer_offer  TO loyalty_analyst;
GRANT SELECT ON loyalty_db.points_ledger   TO loyalty_analyst;
GRANT SELECT (customer_id, tier_id, registration_date, is_active) ON loyalty_db.customer TO loyalty_analyst;

CREATE USER IF NOT EXISTS 'loyalty_app_user'@'localhost'     IDENTIFIED BY RANDOM PASSWORD DEFAULT ROLE loyalty_app;
CREATE USER IF NOT EXISTS 'loyalty_analyst_user'@'localhost' IDENTIFIED BY RANDOM PASSWORD DEFAULT ROLE loyalty_analyst;
