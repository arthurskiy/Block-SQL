CREATE DATABASE Customers_transactions;
UPDATE customers SET Gender = NULL WHERE Gender = "";
UPDATE customers SET Age = NULL WHERE Age = "";
ALTER TABLE customers MODIFY AGE INT NULL;

SELECT * FROM customers;

CREATE TABLE Transactions
(date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2));


LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS (1).csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';


WITH filtered_tx AS (
    SELECT
        t.ID_client,
        DATE_FORMAT(DATE(t.date_new), '%Y-%m-01') AS month_dt,
        t.Id_check,
        t.Sum_payment
    FROM transactions t
    WHERE DATE(t.date_new) >= DATE '2015-06-01'
      AND DATE(t.date_new) <  DATE '2016-06-01'
),
checks_agg AS (
    SELECT
        ID_client,
        month_dt,
        Id_check,
        SUM(Sum_payment) AS check_sum,
        COUNT(*) AS rows_in_check
    FROM filtered_tx
    GROUP BY ID_client, month_dt, Id_check
),
client_stats AS (
    SELECT
        ID_client,
        COUNT(DISTINCT month_dt) AS active_months,
        SUM(check_sum) AS total_amount,
        COUNT(Id_check) AS total_checks,
        SUM(rows_in_check) AS total_rows,
        AVG(check_sum) AS avg_check,
        SUM(check_sum) / 12.0 AS avg_monthly_amount
    FROM checks_agg
    GROUP BY ID_client
)
SELECT
    c.Id_client,
    ROUND(s.avg_check, 2) AS avg_check,
    ROUND(s.avg_monthly_amount, 2) AS avg_monthly_amount,
    s.total_checks,
    s.total_rows,
    ROUND(s.total_amount, 2) AS total_amount
FROM client_stats s
JOIN customers c ON c.Id_client = s.ID_client
WHERE s.active_months = 12
ORDER BY c.Id_client;




WITH filtered_tx AS (
    SELECT
        ID_client,
        DATE_FORMAT(DATE(date_new), '%Y-%m') AS ym,
        Id_check,
        Sum_payment
    FROM transactions
    WHERE DATE(date_new) >= DATE '2015-06-01'
      AND DATE(date_new) <= DATE '2016-06-01'
),
checks_per_month AS (
    SELECT
        ym,
        Id_check,
        ID_client,
        SUM(Sum_payment) AS check_sum,
        COUNT(*) AS rows_cnt
    FROM filtered_tx
    GROUP BY ym, Id_check, ID_client
),
monthly_agg AS (
    SELECT
        ym,
        AVG(check_sum) AS avg_check,
        SUM(rows_cnt) AS total_rows,
        COUNT(Id_check) AS total_checks,
        COUNT(DISTINCT ID_client) AS unique_clients,
        SUM(check_sum) AS month_sum
    FROM checks_per_month
    GROUP BY ym
)
SELECT
    ym,
    ROUND(avg_check, 2) AS avg_check,
    total_rows,
    total_checks,
    unique_clients,
    ROUND((total_rows / SUM(total_rows) OVER ()) * 100, 2) AS share_rows_pct,
    ROUND((total_checks / SUM(total_checks) OVER ()) * 100, 2) AS share_checks_pct,
    ROUND((month_sum / SUM(month_sum) OVER ()) * 100, 2) AS share_amount_pct
FROM monthly_agg
ORDER BY ym;



WITH tx_gender AS (
    SELECT
        DATE_FORMAT(DATE(t.date_new), '%Y-%m') AS ym,
        t.ID_client,
        COALESCE(NULLIF(TRIM(c.Gender), ''), 'NA') AS gender,
        t.Sum_payment
    FROM transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE DATE(t.date_new) >= DATE '2015-06-01'
      AND DATE(t.date_new) <= DATE '2016-06-01'
),
by_month_gender AS (
    SELECT
        ym,
        gender,
        COUNT(DISTINCT ID_client) AS clients_cnt,
        SUM(Sum_payment) AS amount_sum
    FROM tx_gender
    GROUP BY ym, gender
)
SELECT
    ym,
    gender,
    clients_cnt,
    ROUND((clients_cnt / SUM(clients_cnt) OVER (PARTITION BY ym)) * 100, 2) AS pct_clients,
    ROUND(amount_sum, 2) AS amount_sum,
    ROUND((amount_sum / SUM(amount_sum) OVER (PARTITION BY ym)) * 100, 2) AS pct_amount
FROM by_month_gender
ORDER BY ym, gender;




WITH tx_age AS (
    SELECT
        t.Id_check,
        t.Sum_payment,
        CASE
            WHEN c.Age IS NULL THEN 'NA'
            ELSE CONCAT(
                CAST(FLOOR(c.Age / 10) * 10 AS UNSIGNED),
                '-',
                CAST(FLOOR(c.Age / 10) * 10 + 9 AS UNSIGNED)
            )
        END AS age_group
    FROM transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE DATE(t.date_new) >= DATE '2015-06-01'
      AND DATE(t.date_new) <= DATE '2016-06-01'
),
age_agg AS (
    SELECT
        age_group,
        SUM(Sum_payment) AS total_amount,
        COUNT(*) AS total_rows,
        COUNT(DISTINCT Id_check) AS total_checks
    FROM tx_age
    GROUP BY age_group
)
SELECT
    age_group,
    ROUND(total_amount, 2) AS total_amount,
    ROUND((total_amount / SUM(total_amount) OVER ()) * 100, 2) AS pct_amount,
    total_rows,
    total_checks,
    ROUND((total_rows / SUM(total_rows) OVER ()) * 100, 2) AS pct_rows
FROM age_agg
ORDER BY age_group;




WITH tx_q AS (
    SELECT
        t.ID_client,
        t.Id_check,
        t.Sum_payment,
        CASE
            WHEN DATE(t.date_new) = DATE '2016-06-01' THEN '2016-06-01'
            ELSE CONCAT(YEAR(DATE(t.date_new)), '-Q', QUARTER(DATE(t.date_new)))
        END AS quarter_label,
        CASE
            WHEN c.Age IS NULL THEN 'NA'
            ELSE CONCAT(
                CAST(FLOOR(c.Age / 10) * 10 AS UNSIGNED),
                '-',
                CAST(FLOOR(c.Age / 10) * 10 + 9 AS UNSIGNED)
            )
        END AS age_group
    FROM transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE DATE(t.date_new) >= DATE '2015-06-01'
      AND DATE(t.date_new) <= DATE '2016-06-01'
),
q_agg AS (
    SELECT
        quarter_label,
        age_group,
        SUM(Sum_payment) AS q_amount,
        COUNT(*) AS q_rows,
        COUNT(DISTINCT Id_check) AS q_checks,
        COUNT(DISTINCT ID_client) AS q_clients
    FROM tx_q
    GROUP BY quarter_label, age_group
)
SELECT
    quarter_label,
    age_group,
    ROUND(q_amount, 2) AS q_amount,
    ROUND(q_amount / NULLIF(q_clients, 0), 2) AS avg_amount_per_client,
    ROUND(q_rows / NULLIF(q_clients, 0), 2) AS avg_rows_per_client,
    ROUND((q_amount / SUM(q_amount) OVER (PARTITION BY quarter_label)) * 100, 2) AS pct_amount_in_q,
    ROUND((q_rows / SUM(q_rows) OVER (PARTITION BY quarter_label)) * 100, 2) AS pct_rows_in_q
FROM q_agg
ORDER BY quarter_label, age_group;




