-- 05_advanced_sql.sql
-- Advanced Analytics demonstrating Window Functions, CTEs, and Subqueries

/* =========================================================
   CTEs & WINDOW FUNCTIONS
========================================================= */

-- 1. Month-Over-Month (MoM) Revenue Growth using LAG()
WITH MonthlyRevenue AS (
    SELECT 
        TO_CHAR(dispatch_date, 'YYYY-MM') AS month_year,
        SUM(shipment_value_inr) AS total_revenue
    FROM shipments
    GROUP BY TO_CHAR(dispatch_date, 'YYYY-MM')
)
SELECT 
    month_year,
    total_revenue,
    LAG(total_revenue, 1) OVER (ORDER BY month_year) AS prev_month_revenue,
    ROUND(((total_revenue - LAG(total_revenue, 1) OVER (ORDER BY month_year)) / 
          NULLIF(LAG(total_revenue, 1) OVER (ORDER BY month_year), 0)) * 100, 2) AS mom_growth_percentage
FROM MonthlyRevenue;

-- 2. Forecasting Next Month's Volume using LEAD()
WITH MonthlyVolume AS (
    SELECT 
        TO_CHAR(dispatch_date, 'YYYY-MM') AS month_year,
        COUNT(shipment_id) AS total_shipments
    FROM shipments
    GROUP BY TO_CHAR(dispatch_date, 'YYYY-MM')
)
SELECT 
    month_year,
    total_shipments,
    LEAD(total_shipments, 1) OVER (ORDER BY month_year) AS next_month_actual,
    LEAD(total_shipments, 1) OVER (ORDER BY month_year) - total_shipments AS volume_difference
FROM MonthlyVolume;

-- 3. Top 3 Customers per Industry using RANK()
WITH RankedCustomers AS (
    SELECT 
        c.industry_type,
        c.company_name,
        SUM(rr.amount_billed) AS total_revenue,
        RANK() OVER (PARTITION BY c.industry_type ORDER BY SUM(rr.amount_billed) DESC) as industry_rank
    FROM customers c
    JOIN shipments s ON c.customer_id = s.customer_id
    JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
    GROUP BY c.industry_type, c.company_name
)
SELECT industry_type, company_name, total_revenue, industry_rank
FROM RankedCustomers
WHERE industry_rank <= 3;

-- 4. Worst Performing Routes using DENSE_RANK()
WITH RouteDelays AS (
    SELECT 
        r.source_city,
        r.destination_city,
        SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(*) AS delay_ratio
    FROM routes r
    JOIN shipments s ON r.route_id = s.route_id
    GROUP BY r.source_city, r.destination_city
)
SELECT 
    source_city, 
    destination_city, 
    delay_ratio,
    DENSE_RANK() OVER (ORDER BY delay_ratio DESC) AS worst_route_rank
FROM RouteDelays
WHERE delay_ratio > 0.20; -- Only show highly delayed routes

-- 5. Shipment Event Tracking using ROW_NUMBER()
-- Scenario: Find the most recent tracking event for every active shipment.
WITH LatestEvents AS (
    SELECT 
        shipment_id,
        event_type,
        location,
        event_timestamp,
        ROW_NUMBER() OVER (PARTITION BY shipment_id ORDER BY event_timestamp DESC) as event_sequence
    FROM shipment_events
)
SELECT shipment_id, event_type, location, event_timestamp
FROM LatestEvents
WHERE event_sequence = 1;

-- 6. Moving Average of Delivery Times (7-Day Rolling)
WITH DailyAverages AS (
    SELECT 
        DATE(actual_delivery_date) AS delivery_day,
        AVG(EXTRACT(EPOCH FROM (actual_delivery_date - dispatch_date))/3600) AS daily_avg_hrs
    FROM shipments
    WHERE shipment_status = 'Delivered'
    GROUP BY DATE(actual_delivery_date)
)
SELECT 
    delivery_day,
    daily_avg_hrs,
    AVG(daily_avg_hrs) OVER (ORDER BY delivery_day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rolling_7_day_avg
FROM DailyAverages;

-- 7. Driver Performance Percentiles using NTILE()
WITH DriverStats AS (
    SELECT 
        d.driver_name,
        COUNT(s.shipment_id) AS trips,
        SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(*) AS delay_rate
    FROM drivers d
    JOIN shipments s ON d.driver_id = s.driver_id
    GROUP BY d.driver_name
    HAVING COUNT(s.shipment_id) > 10
)
SELECT 
    driver_name,
    delay_rate,
    NTILE(4) OVER (ORDER BY delay_rate ASC) AS performance_quartile -- 1 is best (lowest delay), 4 is worst
FROM DriverStats;

-- 8. Customer Revenue Contribution % to Total (Using Window SUM)
WITH CustomerRevenue AS (
    SELECT 
        c.company_name,
        SUM(rr.amount_billed) AS cust_rev
    FROM customers c
    JOIN shipments s ON c.customer_id = s.customer_id
    JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
    GROUP BY c.company_name
)
SELECT 
    company_name,
    cust_rev,
    ROUND((cust_rev / SUM(cust_rev) OVER ()) * 100, 4) AS percentage_of_total_revenue
FROM CustomerRevenue
ORDER BY percentage_of_total_revenue DESC;

-- 9. Identifying Revenue Leakage (Weight discrepancy anomalies) using CTE
WITH InvoiceAnomalies AS (
    SELECT 
        s.shipment_id,
        s.shipment_weight_kg,
        v.capacity_kg,
        rr.amount_billed,
        (rr.amount_billed / s.shipment_weight_kg) AS revenue_per_kg
    FROM shipments s
    JOIN vehicles v ON s.vehicle_id = v.vehicle_id
    JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
)
SELECT * FROM InvoiceAnomalies 
WHERE shipment_weight_kg > 15000 AND revenue_per_kg < 1.0;

-- 10. Fleet Utilization Bottlenecks using CTEs and Filtering
WITH FleetStats AS (
    SELECT 
        vehicle_id,
        COUNT(shipment_id) AS trips_taken,
        AVG(shipment_weight_kg) AS avg_weight_hauled
    FROM shipments
    GROUP BY vehicle_id
)
SELECT 
    v.vehicle_number, 
    v.capacity_kg, 
    fs.avg_weight_hauled,
    (fs.avg_weight_hauled / v.capacity_kg) * 100 AS utilization_pct
FROM FleetStats fs
JOIN vehicles v ON fs.vehicle_id = v.vehicle_id
WHERE (fs.avg_weight_hauled / v.capacity_kg) < 0.50; -- Trucks running half-empty

-- 11. YTD (Year-To-Date) Cumulative Revenue Calculation
WITH MonthlyData AS (
    SELECT 
        EXTRACT(YEAR FROM dispatch_date) AS rev_year,
        EXTRACT(MONTH FROM dispatch_date) AS rev_month,
        SUM(shipment_value_inr) AS monthly_revenue
    FROM shipments
    GROUP BY EXTRACT(YEAR FROM dispatch_date), EXTRACT(MONTH FROM dispatch_date)
)
SELECT 
    rev_year,
    rev_month,
    monthly_revenue,
    SUM(monthly_revenue) OVER (PARTITION BY rev_year ORDER BY rev_month) AS ytd_cumulative_revenue
FROM MonthlyData;

-- 12. Identifying Consecutive Delays by Driver (Using LAG)
WITH DriverDelays AS (
    SELECT 
        driver_id,
        shipment_status,
        dispatch_date,
        LAG(shipment_status, 1) OVER (PARTITION BY driver_id ORDER BY dispatch_date) AS prev_trip_status
    FROM shipments
)
SELECT driver_id, COUNT(*) AS consecutive_delay_instances
FROM DriverDelays
WHERE shipment_status = 'Delayed' AND prev_trip_status = 'Delayed'
GROUP BY driver_id
ORDER BY consecutive_delay_instances DESC;

-- 13. Time taken between Hub Scans using LEAD()
WITH HubTracking AS (
    SELECT 
        shipment_id,
        event_type,
        location,
        event_timestamp,
        LEAD(event_timestamp, 1) OVER (PARTITION BY shipment_id ORDER BY event_timestamp) AS next_event_timestamp
    FROM shipment_events
)
SELECT 
    shipment_id,
    event_type,
    location,
    EXTRACT(EPOCH FROM (next_event_timestamp - event_timestamp))/3600 AS hours_at_hub
FROM HubTracking
WHERE event_type = 'Hub Arrival';

-- 14. Top Customer Churn Risk (Declining MoM Volume)
WITH CustVolume AS (
    SELECT 
        customer_id,
        TO_CHAR(booking_date, 'YYYY-MM') AS vol_month,
        COUNT(*) AS total_bookings
    FROM shipments
    GROUP BY customer_id, TO_CHAR(booking_date, 'YYYY-MM')
)
SELECT 
    c.company_name,
    cv.vol_month,
    cv.total_bookings,
    LAG(cv.total_bookings, 1) OVER (PARTITION BY cv.customer_id ORDER BY cv.vol_month) AS prev_month_bookings,
    cv.total_bookings - LAG(cv.total_bookings, 1) OVER (PARTITION BY cv.customer_id ORDER BY cv.vol_month) AS volume_drop
FROM CustVolume cv
JOIN customers c ON cv.customer_id = c.customer_id
WHERE (cv.total_bookings - LAG(cv.total_bookings, 1) OVER (PARTITION BY cv.customer_id ORDER BY cv.vol_month)) < -50;

-- 15. The "Golden Lane" calculation (High Revenue + Low Delay) using CTE Join
WITH LaneRev AS (
    SELECT route_id, SUM(shipment_value_inr) AS rev FROM shipments GROUP BY route_id
),
LaneDelays AS (
    SELECT route_id, SUM(CASE WHEN shipment_status='Delayed' THEN 1 ELSE 0 END)::DECIMAL/COUNT(*) AS delay_pct FROM shipments GROUP BY route_id
)
SELECT 
    r.source_city, 
    r.destination_city, 
    lr.rev, 
    ld.delay_pct
FROM routes r
JOIN LaneRev lr ON r.route_id = lr.route_id
JOIN LaneDelays ld ON r.route_id = ld.route_id
WHERE ld.delay_pct < 0.10
ORDER BY lr.rev DESC;
