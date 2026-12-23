-- =====================================================================
-- UPI Payment Failure Intelligence: SQL analysis (synthetic data)
-- Table: upi_transactions (507,582 rows: 500,000 originals + 7,582 retries)
-- Originals have a NULL original_txn_id; retries point to the original txn_id.
-- Written for DuckDB; works in PostgreSQL with minor changes.
-- =====================================================================

-- 0. Data checks: row counts, duplicates, blanks
SELECT
    COUNT(*)                                            AS total_rows,
    COUNT(*) FILTER (WHERE original_txn_id IS NULL)     AS original_txns,
    COUNT(*) FILTER (WHERE original_txn_id IS NOT NULL) AS retry_txns,
    COUNT(*) - COUNT(DISTINCT txn_id)                   AS duplicate_txn_ids,
    COUNT(*) FILTER (WHERE amount IS NULL)              AS null_amounts,
    COUNT(*) FILTER (WHERE status = 'FAILED' AND failure_reason IS NULL) AS failed_without_reason
FROM upi_transactions;

-- 1. Total transactions and status distribution
SELECT status,
       COUNT(*) AS txns,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM upi_transactions
GROUP BY status;

-- 2. Overall success and failure rates (and failed value)
SELECT COUNT(*) AS total_txns,
       COUNT(*) FILTER (WHERE status = 'SUCCESS') AS successful,
       COUNT(*) FILTER (WHERE status = 'FAILED')  AS failed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'SUCCESS') / COUNT(*), 2) AS success_rate_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'FAILED')  / COUNT(*), 2) AS failure_rate_pct,
       ROUND(SUM(amount) FILTER (WHERE status = 'FAILED'), 2) AS failed_value
FROM upi_transactions;

-- 3. Bank-wise failure analysis, ranked by failed value
SELECT sender_bank,
       COUNT(*) AS attempts,
       COUNT(*) FILTER (WHERE status = 'FAILED') AS failed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'FAILED') / COUNT(*), 2) AS failure_rate_pct,
       ROUND(SUM(amount) FILTER (WHERE status = 'FAILED'), 2) AS failed_value,
       RANK() OVER (ORDER BY SUM(amount) FILTER (WHERE status = 'FAILED') DESC) AS rank_by_failed_value
FROM upi_transactions
GROUP BY sender_bank
ORDER BY rank_by_failed_value;

-- 4. UPI app-wise failure analysis
SELECT app,
       COUNT(*) AS attempts,
       COUNT(*) FILTER (WHERE status = 'FAILED') AS failed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'FAILED') / COUNT(*), 2) AS failure_rate_pct,
       ROUND(SUM(amount) FILTER (WHERE status = 'FAILED'), 2) AS failed_value
FROM upi_transactions
GROUP BY app
ORDER BY failure_rate_pct DESC;

-- 5. Hour-wise failure trend (which hours fail most?)
SELECT EXTRACT(hour FROM "timestamp") AS hour_of_day,
       COUNT(*) AS attempts,
       COUNT(*) FILTER (WHERE status = 'FAILED') AS failed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'FAILED') / COUNT(*), 2) AS failure_rate_pct
FROM upi_transactions
GROUP BY hour_of_day
ORDER BY failure_rate_pct DESC;

-- 6. Failure reason analysis
SELECT failure_reason,
       COUNT(*) AS failed_txns,
       ROUND(SUM(amount), 2) AS failed_value,
       ROUND(100.0 * SUM(amount) / SUM(SUM(amount)) OVER (), 2) AS pct_of_failed_value
FROM upi_transactions
WHERE status = 'FAILED'
GROUP BY failure_reason
ORDER BY failed_value DESC;

-- 7. Amount-range failure analysis
SELECT CASE
           WHEN amount < 500  THEN '1. Below 500'
           WHEN amount < 2000 THEN '2. 500-1,999'
           WHEN amount < 5000 THEN '3. 2,000-4,999'
           ELSE                    '4. 5,000+'
       END AS amount_range,
       COUNT(*) AS attempts,
       COUNT(*) FILTER (WHERE status = 'FAILED') AS failed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'FAILED') / COUNT(*), 2) AS failure_rate_pct
FROM upi_transactions
GROUP BY amount_range
ORDER BY amount_range;

-- 8. Retry success rate
SELECT COUNT(*) AS retry_attempts,
       COUNT(*) FILTER (WHERE status = 'SUCCESS') AS successful_retries,
       COUNT(*) FILTER (WHERE status = 'FAILED')  AS failed_retries,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'SUCCESS') / COUNT(*), 2) AS retry_success_rate_pct
FROM upi_transactions
WHERE original_txn_id IS NOT NULL;

-- 9. Unrecovered payment value:
--    original payments that failed and never succeeded on any retry
SELECT COUNT(*) AS unrecovered_txns,
       ROUND(SUM(o.amount), 2) AS unrecovered_value
FROM upi_transactions o
WHERE o.original_txn_id IS NULL
  AND o.status = 'FAILED'
  AND NOT EXISTS (
      SELECT 1
      FROM upi_transactions r
      WHERE r.original_txn_id = o.txn_id
        AND r.status = 'SUCCESS'
  );

-- 10. Estimated recovery by failure reason
--     Preventable % are ASSUMPTIONS, same as the FixPlan table in Power BI.
WITH fix_plan AS (
    SELECT * FROM (VALUES
        ('BANK_TIMEOUT',        0.40),
        ('NETWORK_ERROR',       0.30),
        ('PSP_TECHNICAL_ERROR', 0.40),
        ('LIMIT_EXCEEDED',      0.20)
    ) AS f(failure_reason, preventable)
),
unrecovered AS (
    SELECT o.failure_reason, SUM(o.amount) AS unrecovered_value
    FROM upi_transactions o
    WHERE o.original_txn_id IS NULL
      AND o.status = 'FAILED'
      AND NOT EXISTS (
          SELECT 1 FROM upi_transactions r
          WHERE r.original_txn_id = o.txn_id AND r.status = 'SUCCESS'
      )
    GROUP BY o.failure_reason
)
SELECT u.failure_reason,
       ROUND(u.unrecovered_value, 2)                AS unrecovered_value,
       f.preventable,
       ROUND(u.unrecovered_value * f.preventable, 2) AS est_recovery
FROM unrecovered u
JOIN fix_plan f USING (failure_reason)
ORDER BY est_recovery DESC;
