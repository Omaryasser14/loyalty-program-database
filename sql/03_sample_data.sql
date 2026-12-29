-- Fictional sample data. Everyone starts as Silver; the trigger promotes
-- customers as their ledger entries are inserted.
USE loyalty_db;
START TRANSACTION;

INSERT INTO membership_tier (tier_name, min_points_required, discount_percentage, points_multiplier) VALUES
('Silver',       0,  0.00, 1.00),
('Gold',      5000, 10.00, 1.25),
('Platinum', 15000, 15.00, 1.50);

-- Real bcrypt hashes of random strings that were not kept
INSERT INTO customer (first_name, last_name, email, password_hash, phone, date_of_birth, registration_date) VALUES
('Adam', 'Lotfy', 'adam.lotfy@example.com', '$2b$04$nIK3OInpX5mlNnNyZVrzkeD2oxpshzca7vQcqfiQm650wyQkgigtC', '+20-555-0001', '1998-05-15', '2025-01-01'),
('Mariam', 'Shawky', 'mariam.shawky@example.com', '$2b$04$.MaM6KZ5sPI1shZJ9RMJn.edBq27Z9dZhLlTE33uVkD4AsIVwS2jy', '+20-555-0002', '1999-08-22', '2025-01-01'),
('Hassan', 'Reda', 'hassan.reda@example.com', '$2b$04$9exFsWmDS1wMpXFZqpy3p.eBvRJUULqg6o9kwqQLzANeBL07dU1bu', '+20-555-0003', '2000-01-10', '2025-01-01'),
('Mona', 'Ramzy', 'mona.ramzy@example.com', '$2b$04$DKxdJPNssR9aL8TUsMEa2OP5BMkVZIwqMskTKWnScc4fcDQ/k5Pm2', '+20-555-0004', '1991-04-10', '2025-01-01'),
('Ahmed', 'Adel', 'ahmed.adel@example.com', '$2b$04$0QLCEMdoX6kHWqO8MqGrd.h5/BQtTu0T6mb689RBPT9kaACIQOPum', '+20-555-0005', '1985-11-30', '2025-01-01'),
('Sara', 'Kamal', 'sara.kamal@example.com', '$2b$04$B7QmWB1LJ0iR8loOcPkk4OzuzbfaGq7wK6R0x1U0Q4DpidrfJa4Xy', '+20-555-0006', '1995-02-14', '2025-01-01'),
('Khaled', 'Hassan', 'khaled.hassan@example.com', '$2b$04$yauLeo/H7xSYUo6WsBUfF.vP9QByO8vby8F50yQoq4UlrHwn6scI6', '+20-555-0007', '1988-07-07', '2025-01-01'),
('Nour', 'Tariq', 'nour.tariq@example.com', '$2b$04$Nv93RvBCiXpAoBnHFGv2aeqaTiPEllBo/.yE9k.WrxFcgUcdc3IJ.', '+20-555-0008', '1992-09-18', '2025-01-01'),
('Youssef', 'Sami', 'youssef.sami@example.com', '$2b$04$GyknDtaYZ9San.koocIvzulPY20Ca5cKuaqWuGTM6cGOlhhCBQKka', '+20-555-0009', '1997-12-05', '2025-01-01'),
('Hoda', 'Nabil', 'hoda.nabil@example.com', '$2b$04$F0mAucBA4i4dZWJbZgiaNO.X8lPal1HSicbrDC438k0H53/451Nai', '+20-555-0010', '1983-03-25', '2025-01-01'),
('Tarek', 'Fahmy', 'tarek.fahmy@example.com', '$2b$04$MEa7/xIr3jxb9WDQ1rotP.JlDe45Xj6Hjzbj5Qh97BPlKZUE3Wfqy', '+20-555-0011', '1990-06-12', '2025-01-01'),
('Laila', 'Mostafa', 'laila.mostafa@example.com', '$2b$04$lNdC1.fAKVhWRy8TrF.Uc.y1KgLL5OvYnQQaRlMxtUOBQxILupQ5y', '+20-555-0012', '1996-08-08', '2025-01-01'),
('Mahmoud', 'Zaki', 'mahmoud.zaki@example.com', '$2b$04$GA0xp93KesJhrWhk9Iosr.JrifW32f2m2kx13detX5vg2EX7taNwu', '+20-555-0013', '1987-10-21', '2025-01-01'),
('Salma', 'Gamal', 'salma.gamal@example.com', '$2b$04$oF3JGUordjhGo2pbs7UbcO2/CraqgVjhyozqU.ExmJWagsSGlBbeK', '+20-555-0014', '1994-01-05', '2025-01-01'),
('Kareem', 'Waleed', 'kareem.waleed@example.com', '$2b$04$ZdScEkcPI5f9CsM1HfrTDezfe41RnQVT/03xA0zLaL7SVRJTBjomS', '+20-555-0015', '1989-05-19', '2025-01-01'),
('Farah', 'Emad', 'farah.emad@example.com', '$2b$04$HZSlW8d0iSltqU.qiI003Oabdbe/HOSuwRtgzgaEFXWI7qhy6D.fq', '+20-555-0016', '1993-11-11', '2025-01-01'),
('Rami', 'Said', 'rami.said@example.com', '$2b$04$bsZYZWMnBSU6vMgPzEHXcebsib.lmHX0UDOd9w7HyTKpX0XcI0dNO', '+20-555-0017', '1986-04-30', '2025-01-01'),
('Aya', 'Magdy', 'aya.magdy@example.com', '$2b$04$q0zUyAOVJ4Eoy2AUvxsxDuR4sTA9ZIUEhF8mLzX/9g4l1OLQ4jXf.', '+20-555-0018', '1998-02-28', '2025-01-01'),
('Mostafa', 'Ali', 'mostafa.ali@example.com', '$2b$04$zrGo9mhUFqMhzxN106BgWebE/bxpuVMCz7FZaVjXq0a6wYDs9EHjq', '+20-555-0019', '1991-09-09', '2025-01-01'),
('Rana', 'Raouf', 'rana.raouf@example.com', '$2b$04$J0AnQhAo74CiaEzavGDlYeDeLhdI9sFp3/a4aZtTmGhXCUqw1OK7K', '+20-555-0020', '1995-07-24', '2025-01-01');

INSERT INTO product (product_name, category, price, points_per_dollar) VALUES
('Wireless Mouse',              'Electronics', 450.00,  10),
('Mechanical Keyboard',         'Electronics', 1200.00, 12),
('27-inch Monitor',             'Electronics', 4500.00, 15),
('USB-C Hub',                   'Electronics', 850.00,  10),
('Notebook',                    'Stationery',  50.00,   5),
('Blue Pen Set',                'Stationery',  30.00,   5),
('Highlighter Pack',            'Stationery',  45.00,   5),
('Desk Organizer',              'Office',      150.00,  8),
('Ergonomic Chair',             'Furniture',   3500.00, 15),
('Standing Desk',               'Furniture',   5500.00, 15),
('Coffee Mug',                  'Office',      80.00,   5),
('Water Bottle',                'Office',      120.00,  5),
('Laptop Stand',                'Office',      300.00,  8),
('Webcam',                      'Electronics', 900.00,  10),
('Noise Cancelling Headphones', 'Electronics', 2500.00, 12),
('Bluetooth Speaker',           'Electronics', 600.00,  10),
('Mouse Pad',                   'Office',      70.00,   5),
('Printer Paper',               'Stationery',  100.00,  5),
('Laser Printer',               'Electronics', 3200.00, 12),
('Ink Cartridge',               'Electronics', 400.00,  10);

INSERT INTO purchase (customer_id, purchase_date, total_amount, points_earned) VALUES
( 1, '2025-01-10 10:30:00',  4500.00, 67500),
( 2, '2025-01-12 14:15:00',  1200.00, 14400),
( 3, '2025-01-15 09:45:00',  3500.00, 52500),
( 4, '2025-02-01 11:20:00',    50.00,   250),
( 5, '2025-02-05 16:40:00',   850.00,  8500),
( 6, '2025-02-10 13:10:00',   150.00,  1200),
( 7, '2025-02-14 18:05:00',  5500.00, 82500),
( 8, '2025-03-01 10:00:00',   900.00,  9000),
( 9, '2025-03-03 15:30:00',   450.00,  4500),
(10, '2025-03-08 12:20:00',    80.00,   400),
(11, '2025-03-12 17:50:00',  2500.00, 30000),
(12, '2025-04-02 09:15:00',  3200.00, 38400),
(13, '2025-04-05 14:00:00',   100.00,   500),
(14, '2025-04-10 11:45:00',   600.00,  6000),
(15, '2025-04-15 16:10:00',    30.00,   150),
(16, '2025-05-01 10:30:00',    70.00,   350),
(17, '2025-05-05 13:40:00',   120.00,   600),
(18, '2025-05-10 18:25:00',   300.00,  2400),
(19, '2025-05-15 09:55:00',    45.00,   225),
(20, '2025-05-20 15:20:00',   400.00,  4000);

INSERT INTO purchase_item (purchase_id, product_id, quantity, unit_price) VALUES
( 1,  3, 1, 4500.00),
( 2,  2, 1, 1200.00),
( 3,  9, 1, 3500.00),
( 4,  5, 1,   50.00),
( 5,  4, 1,  850.00),
( 6,  8, 1,  150.00),
( 7, 10, 1, 5500.00),
( 8, 14, 1,  900.00),
( 9,  1, 1,  450.00),
(10, 11, 1,   80.00),
(11, 15, 1, 2500.00),
(12, 19, 1, 3200.00),
(13, 18, 1,  100.00),
(14, 16, 1,  600.00),
(15,  6, 1,   30.00),
(16, 17, 1,   70.00),
(17, 12, 1,  120.00),
(18, 13, 1,  300.00),
(19,  7, 1,   45.00),
(20, 20, 1,  400.00);

-- Each purchase earns exactly the points stored on it
INSERT INTO points_ledger (customer_id, transaction_type, points, purchase_id, created_at, notes)
SELECT customer_id, 'EARN', points_earned, purchase_id, purchase_date, CONCAT('Earned on purchase #', purchase_id)
FROM   purchase ORDER BY purchase_id;

INSERT INTO offer (offer_name, description, discount_type, discount_value, points_cost, start_date, end_date, min_tier_id) VALUES
('Welcome Bonus',       '10% off next purchase',    'PERCENTAGE',   10.00,  100, '2025-01-01', '2035-12-31', 1),
('Gold Member Special', '50 off orders over 200',   'FIXED_AMOUNT', 50.00, 2000, '2025-01-01', '2035-12-31', 2),
('Platinum Exclusive',  'Free ergonomic mouse pad', 'FREE_ITEM',     1.00, 5000, '2025-01-01', '2035-12-31', 3),
('Summer Sale 2025',    '15% off all electronics',  'PERCENTAGE',   15.00, 1000, '2025-06-01', '2025-08-31', 1),
('Back to School 2025', '20 off stationery',        'FIXED_AMOUNT', 20.00,  300, '2025-08-01', '2025-09-30', 1);

INSERT INTO customer_offer (customer_id, offer_id, assigned_date, redeemed_date) VALUES
( 1, 1, '2025-06-01', NULL), ( 1, 3, '2025-06-01', NULL),
( 2, 1, '2025-06-01', '2025-06-10'), ( 2, 2, '2025-06-01', NULL),
( 3, 3, '2025-06-01', NULL), ( 4, 1, '2025-06-01', NULL),
( 5, 2, '2025-06-01', '2025-06-12'), ( 6, 4, '2025-06-01', NULL),
( 7, 3, '2025-06-01', NULL), ( 8, 2, '2025-06-01', NULL),
( 9, 1, '2025-06-01', '2025-06-15'), (10, 1, '2025-06-01', NULL),
(11, 2, '2025-06-01', NULL), (12, 3, '2025-06-01', '2025-06-20'),
(13, 1, '2025-06-01', NULL), (14, 2, '2025-06-01', NULL),
(15, 1, '2025-06-01', NULL), (16, 1, '2025-06-01', '2025-06-25'),
(17, 1, '2025-06-01', NULL), (18, 1, '2025-06-01', NULL);

-- Redeemed offers have a matching debit
INSERT INTO points_ledger (customer_id, transaction_type, points, customer_offer_id, created_at, notes)
SELECT co.customer_id, 'REDEEM', -o.points_cost, co.customer_offer_id, co.redeemed_date, CONCAT('Redeemed offer #', o.offer_id)
FROM   customer_offer co JOIN offer o ON o.offer_id = co.offer_id
WHERE  co.is_redeemed ORDER BY co.redeemed_date;

COMMIT;

-- Two multi-item purchases through the procedure, dated today. Both customers
-- get their tier discount and points multiplier.
CALL record_purchase(3, '[{"product_id": 11, "quantity": 2}, {"product_id": 5, "quantity": 4}]', @id);
CALL record_purchase(2, '[{"product_id": 1, "quantity": 1}, {"product_id": 17, "quantity": 1}]', @id);
