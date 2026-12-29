# Customer Loyalty Program Database

A MySQL 8 database for a retail loyalty program: customers earn points on purchases, move up through membership tiers, and spend points on offers. The rules that protect points are enforced in the database, so application code cannot bypass them.

## Highlights

- **Append-only points ledger.** The balance is always the sum of the ledger, and triggers block edits and deletions.
- **Safe transactions.** `record_purchase` and `redeem_points` read prices, discounts and point costs from the database, never from the caller. Each one either completes fully or changes nothing.
- **No double spending.** Row locks make simultaneous redemptions for one customer run in turn.
- **Automatic tiers.** A trigger promotes customers as they earn points.
- **Least privilege.** The app can change points only through the procedures. The analyst role cannot read emails, phone numbers or password hashes.
- **36 automated tests**, written in plain SQL.

## Schema

```mermaid
erDiagram
    MEMBERSHIP_TIER ||--o{ CUSTOMER : "classifies"
    MEMBERSHIP_TIER ||--o{ OFFER : "minimum tier for"
    CUSTOMER ||--o{ PURCHASE : "makes"
    PURCHASE ||--o{ PURCHASE_ITEM : "contains"
    PRODUCT ||--o{ PURCHASE_ITEM : "sold as"
    CUSTOMER ||--o{ CUSTOMER_OFFER : "receives"
    OFFER ||--o{ CUSTOMER_OFFER : "assigned as"
    CUSTOMER ||--o{ POINTS_LEDGER : "owns"
    PURCHASE |o--o| POINTS_LEDGER : "earns"
    CUSTOMER_OFFER |o--o| POINTS_LEDGER : "costs"

    MEMBERSHIP_TIER {
        int tier_id PK
        varchar tier_name UK
        int min_points_required UK
        decimal discount_percentage
        decimal points_multiplier
    }
    CUSTOMER {
        int customer_id PK
        varchar first_name
        varchar last_name
        varchar email UK
        char password_hash
        varchar phone
        date date_of_birth
        date registration_date
        int tier_id FK
        boolean is_active
    }
    PRODUCT {
        int product_id PK
        varchar product_name
        varchar category
        decimal price
        int points_per_dollar
        boolean is_available
    }
    PURCHASE {
        int purchase_id PK
        int customer_id FK
        timestamp purchase_date
        decimal discount_percentage
        decimal total_amount
        int points_earned
    }
    PURCHASE_ITEM {
        int item_id PK
        int purchase_id FK
        int product_id FK
        int quantity
        decimal unit_price
        decimal subtotal
    }
    OFFER {
        int offer_id PK
        varchar offer_name
        text description
        varchar discount_type
        decimal discount_value
        int points_cost
        date start_date
        date end_date
        int min_tier_id FK
    }
    CUSTOMER_OFFER {
        int customer_offer_id PK
        int customer_id FK
        int offer_id FK
        date assigned_date
        date redeemed_date
        boolean is_redeemed
    }
    POINTS_LEDGER {
        int ledger_id PK
        int customer_id FK
        varchar transaction_type
        int points
        int purchase_id FK
        int customer_offer_id FK
        timestamp created_at
        varchar notes
    }
```

## Run it

Needs MySQL 8.0.18 or later. **The install script drops any existing `loyalty_db`.** From the repository folder:

```bash
mysql -u root -p -e "source install.sql"
mysql -u root -p -t -e "source sql/04_queries.sql"
```

In MySQL Workbench, open and run the files `01` to `04` in order instead.

Run the tests (this also rebuilds the database):

```bash
mysql -u root -p -t -e "source tests/run_tests.sql"
```

Create the users last, and run this file again after any rebuild. MySQL generates the passwords and shows them once:

```bash
mysql -u root -p -t -e "source sql/05_security.sql"
```

Try the procedures:

```sql
CALL record_purchase(3, '[{"product_id": 11, "quantity": 2}]', @purchase_id);
CALL redeem_points(1, 3);
SELECT * FROM v_customer_summary WHERE customer_id IN (1, 3);
```

| File | Purpose |
|---|---|
| `sql/01_schema.sql` | Tables, constraints and indexes |
| `sql/02_routines.sql` | Triggers, procedures and the dashboard view |
| `sql/03_sample_data.sql` | Fictional sample data |
| `sql/04_queries.sql` | CRUD, joins, aggregates, subqueries and window functions |
| `sql/05_security.sql` | Roles, users and privileges |
| `sql/06_index_benchmark.sql` | Index measurements |
| `tests/run_tests.sql` | Automated tests |

## Index results

Measured with `EXPLAIN ANALYZE` on 200,000 generated rows (MySQL 8.0.46, one run; times vary by machine). The "before" plan makes the index invisible to the optimiser.

| Query | Before | After |
|---|---|---|
| Points balance of one customer | full scan, 200,000 rows, 30.4 ms | covering index, 40 rows, 0.02 ms |
| Revenue for one week | full scan, 200,000 rows, 35.7 ms | range scan, 1,440 rows, 1.2 ms |

## Design decisions

- **Ledger instead of a balance column.** A stored balance can drift away from its history. Summing the ledger costs a little more per read, and the covering index keeps that cheap.
- **Snapshots at checkout.** Unit price, discount, total and points are stored with the purchase, so later price or tier changes do not rewrite history. The total and points are deliberate redundancy, and the tests check that they match the items and the ledger.
- **Tiers depend on points earned, not the balance**, so spending points never delays a promotion.
- **Totals are summed before joining.** Joining the ledger and purchases directly multiplies their rows and inflates both sums. `v_customer_summary` avoids this.
- **Date of birth is checked by a trigger**, because MySQL does not allow `CURRENT_DATE` in a CHECK constraint.

## Limitations

- Tiers never go down, and nothing creates `EXPIRE` entries yet.
- Redeeming an offer records it as used, but does not apply its discount to a purchase.
- There is no application layer. Passwords must be hashed with bcrypt before they reach the database.

## Team

Built by Amr Yehia, Omar Shibl and Omar Mashhour for Fundamentals of Database Systems (CSE462a), MSA University, 2026.

The SQL was revised after the course submission: the original schema was corrected, and the purchase procedure, tests, roles and benchmark were added.
