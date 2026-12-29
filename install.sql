-- Builds loyalty_db with sample data. WARNING: drops loyalty_db if it exists.
-- Run from the repository root:  mysql -u root -p -e "source install.sql"
SOURCE sql/01_schema.sql
SOURCE sql/02_routines.sql
SOURCE sql/03_sample_data.sql
