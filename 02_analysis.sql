/* =========================================================================
   SIZWE COFFEE (PTY) LTD - FY2025 CAPSTONE ANALYSIS
   Author: shudufhadzo mashamba
   Tool: Databricks SQL
   Description: This script contains all queries used to diagnose the margin
                drop, follow the cash flow, and build the venture case.
   ========================================================================= */


/* =========================================================================
   PHASE 1: UNDERSTAND THE BUSINESS
   ========================================================================= */

-- 1.1 CONTROL TOTAL PROOF
-- Proves that the FY2025 revenue ties exactly to the brief (R480,000,023.35)
SELECT 
    SUM(line_revenue) AS total_revenue
FROM sizwe_sales_lines sl
JOIN sizwe_sales_orders so ON sl.order_id = so.order_id
WHERE so.order_date >= '2024-07-01' AND so.order_date <= '2025-06-30';

-- 1.2 DATA PROFILING & INTEGRITY GAPS

-- Gap 1: Orphan Order Lines (Lines with no Order)
SELECT COUNT(*) AS orphan_lines
FROM sizwe_sales_lines sl
LEFT JOIN sizwe_sales_orders so ON sl.order_id = so.order_id
WHERE so.order_id IS NULL;

-- Gap 2: COGS Location Check (Proving COGS is only in sales_lines)
SELECT 
    COUNT(*) AS total_orders,
    SUM(CASE WHEN sl.cogs IS NOT NULL THEN 1 ELSE 0 END) AS orders_with_cogs
FROM sizwe_sales_orders so
JOIN sizwe_sales_lines sl ON so.order_id = sl.order_id
WHERE so.order_date <= '2024-06-30';

-- Gap 3: Returns / Negative Sales
SELECT 
    COUNT(*) AS negative_unit_lines,
    COALESCE(SUM(units), 0) AS total_negative_units,
    COALESCE(SUM(line_revenue), 0) AS total_negative_revenue
FROM sizwe_sales_lines
WHERE units < 0;

-- Gap 4: Orphan Customers (Orders placed by non-existent customers)
SELECT COUNT(DISTINCT so.customer_id) AS orphan_customers
FROM sizwe_sales_orders so
LEFT JOIN sizwe_customers c ON so.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- Gap 5: Extreme Discounts (Out of 0-100% bounds)
SELECT COUNT(*) AS extreme_discounts
FROM sizwe_sales_lines
WHERE discount_pct > 1.0 OR discount_pct < 0;

-- Gap 6: Future Dates (Orders logged after FY2025 ended)
SELECT COUNT(*) AS future_orders
FROM sizwe_sales_orders
WHERE order_date > '2025-06-30';

-- Gap 7: Time Travel Payments (Settled before invoiced)
SELECT COUNT(*) AS time_travel_payments
FROM sizwe_ar_ledger
WHERE settlement_date < invoice_date;


/* =========================================================================
   PHASE 2: DIAGNOSE THE MARGIN
   ========================================================================= */

-- 2.1 TOTAL MARGIN DROP (FY2024 vs FY2025)
SELECT 
    CASE 
        WHEN so.order_date BETWEEN '2023-07-01' AND '2024-06-30' THEN 'FY2024'
        WHEN so.order_date BETWEEN '2024-07-01' AND '2025-06-30' THEN 'FY2025'
    END AS fiscal_year,
    SUM(sl.line_revenue) AS total_revenue,
    SUM(sl.cogs) AS total_cogs,
    (SUM(sl.line_revenue) - SUM(sl.cogs)) / SUM(sl.line_revenue) AS gross_margin_pct
FROM sizwe_sales_lines sl
JOIN sizwe_sales_orders so ON sl.order_id = so.order_id
WHERE so.order_date BETWEEN '2023-07-01' AND '2025-06-30'
GROUP BY fiscal_year
ORDER BY fiscal_year;

-- 2.2 TESTING THE DISCOUNTING HYPOTHESIS
-- Proves that discounts were flat, but costs rose faster than prices.
SELECT 
    CASE 
        WHEN so.order_date BETWEEN '2023-07-01' AND '2024-06-30' THEN 'FY2024'
        WHEN so.order_date BETWEEN '2024-07-01' AND '2025-06-30' THEN 'FY2025'
    END AS fiscal_year,
    SUM(sl.units) AS total_units,
    SUM(sl.line_revenue) / SUM(sl.units) AS avg_selling_price,
    SUM(sl.cogs) / SUM(sl.units) AS avg_unit_cost,
    AVG(sl.discount_pct) AS avg_discount_pct
FROM sizwe_sales_lines sl
JOIN sizwe_sales_orders so ON sl.order_id = so.order_id
WHERE so.order_date BETWEEN '2023-07-01' AND '2025-06-30'
GROUP BY fiscal_year
ORDER BY fiscal_year;


/* =========================================================================
   PHASE 3: FOLLOW THE CASH
   ========================================================================= */

-- 3.1 DAYS SALES OUTSTANDING (DSO) CALCULATION
WITH revenue_data AS (
    SELECT 
        CASE 
            WHEN so.order_date BETWEEN '2023-07-01' AND '2024-06-30' THEN 'FY2024'
            WHEN so.order_date BETWEEN '2024-07-01' AND '2025-06-30' THEN 'FY2025'
        END AS fy,
        SUM(sl.line_revenue) AS total_revenue
    FROM sizwe_sales_lines sl
    JOIN sizwe_sales_orders so ON sl.order_id = so.order_id
    WHERE so.order_date BETWEEN '2023-07-01' AND '2025-06-30'
    GROUP BY fy
),
ar_data AS (
    SELECT 
        'FY2024' AS fy,
        SUM(invoice_amount - amount_settled) AS ar_balance
    FROM sizwe_ar_ledger
    WHERE invoice_date <= '2024-06-30' 
      AND (settlement_date IS NULL OR settlement_date > '2024-06-30')
    UNION ALL
    SELECT 
        'FY2025' AS fy,
        SUM(invoice_amount - amount_settled) AS ar_balance
    FROM sizwe_ar_ledger
    WHERE invoice_date <= '2025-06-30' 
      AND (settlement_date IS NULL OR settlement_date > '2025-06-30')
)
SELECT 
    r.fy,
    r.total_revenue,
    a.ar_balance,
    (a.ar_balance / r.total_revenue) * 365 AS days_sales_outstanding_dso
FROM revenue_data r
JOIN ar_data a ON r.fy = a.fy
ORDER BY r.fy;

-- 3.2 AGING ANALYSIS (FY2025)
SELECT 
    CASE 
        WHEN DATEDIFF(day, invoice_date, '2025-06-30') <= 30 THEN '0-30 Days'
        WHEN DATEDIFF(day, invoice_date, '2025-06-30') <= 60 THEN '31-60 Days'
        WHEN DATEDIFF(day, invoice_date, '2025-06-30') <= 90 THEN '61-90 Days'
        ELSE '90+ Days'
    END AS aging_bucket,
    COUNT(*) AS invoice_count,
    SUM(invoice_amount - amount_settled) AS total_owed
FROM sizwe_ar_ledger
WHERE invoice_date <= '2025-06-30' 
  AND (settlement_date IS NULL OR settlement_date > '2025-06-30')
GROUP BY aging_bucket
ORDER BY aging_bucket;

-- 3.3 HIDDEN SELLING COSTS (TOTAL)
SELECT 'Listing Fees' AS cost_type, SUM(fee) AS total_cost
FROM sizwe_listing_fees
WHERE period >= '2024-07-01' AND period <= '2025-06-30'
UNION ALL
SELECT 'Trade Promotions' AS cost_type, SUM(cost) AS total_cost
FROM sizwe_trade_promotions
WHERE start_date >= '2024-07-01' AND start_date <= '2025-06-30';


/* =========================================================================
   PHASE 4: BUILD THE VENTURE CASE (CMASC)
   ========================================================================= */

-- 4.1 GROSS MARGIN BY CHANNEL
SELECT 
    so.channel,
    COUNT(DISTINCT so.order_id) AS total_orders,
    SUM(sl.line_revenue) AS revenue,
    SUM(sl.cogs) AS cogs,
    (SUM(sl.line_revenue) - SUM(sl.cogs)) / SUM(sl.line_revenue) AS gross_margin_pct
FROM sizwe_sales_lines sl
JOIN sizwe_sales_orders so ON sl.order_id = so.order_id
WHERE so.order_date BETWEEN '2024-07-01' AND '2025-06-30'
GROUP BY so.channel
ORDER BY revenue DESC;

-- 4.2 HIDDEN COSTS BY CHANNEL (LISTING FEES)
SELECT 
    c.channel,
    SUM(lf.fee) AS total_listing_fees
FROM sizwe_listing_fees lf
JOIN sizwe_customers c ON lf.customer_id = c.customer_id
WHERE lf.period >= '2024-07-01' AND lf.period <= '2025-06-30'
GROUP BY c.channel;

-- 4.3 HIDDEN COSTS BY CHANNEL (TRADE PROMOTIONS)
SELECT 
    c.channel,
    SUM(tp.cost) AS total_promo_costs
FROM sizwe_trade_promotions tp
JOIN sizwe_customers c ON tp.customer_id = c.customer_id
WHERE tp.start_date >= '2024-07-01' AND tp.start_date <= '2025-06-30'
GROUP BY c.channel;

-- 4.4 AR BALANCE (CASH TIED UP) BY CHANNEL
SELECT 
    c.channel,
    SUM(a.invoice_amount - a.amount_settled) AS ar_balance
FROM sizwe_ar_ledger a
JOIN sizwe_customers c ON a.customer_id = c.customer_id
WHERE a.invoice_date <= '2025-06-30' 
  AND (a.settlement_date IS NULL OR a.settlement_date > '2025-06-30')
GROUP BY c.channel;