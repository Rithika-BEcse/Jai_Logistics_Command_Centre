-- 03_views.sql
-- Analytical Views for Power BI and Dashboarding

-- 1. Revenue Analysis View
-- Purpose: Denormalized flat view for easy slicing by customer, route, and dates in Power BI.
CREATE OR REPLACE VIEW vw_revenue_analysis AS
SELECT 
    s.shipment_id,
    c.company_name,
    c.industry_type,
    c.customer_tier,
    r.source_city,
    r.destination_city,
    s.shipment_weight_kg,
    rr.amount_billed,
    rr.payment_status,
    s.dispatch_date,
    TO_CHAR(s.dispatch_date, 'YYYY-MM') AS dispatch_month
FROM shipments s
JOIN customers c ON s.customer_id = c.customer_id
JOIN routes r ON s.route_id = r.route_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id;

-- 2. Route Performance View
-- Purpose: Aggregate transit times and volume per route.
CREATE OR REPLACE VIEW vw_route_performance AS
SELECT 
    r.source_city,
    r.destination_city,
    COUNT(s.shipment_id) AS total_shipments,
    AVG(EXTRACT(EPOCH FROM (s.actual_delivery_date - s.dispatch_date))/3600) AS avg_actual_transit_hrs,
    r.avg_travel_time_hrs AS standard_transit_hrs,
    SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(s.shipment_id) AS delay_rate
FROM routes r
JOIN shipments s ON r.route_id = s.route_id
WHERE s.shipment_status IN ('Delivered', 'Delayed')
GROUP BY r.source_city, r.destination_city, r.avg_travel_time_hrs;

-- 3. Delay Analysis View
-- Purpose: Deep dive into the root causes of SLA breaches.
CREATE OR REPLACE VIEW vw_delay_analysis AS
SELECT 
    dr.delay_reason,
    COUNT(dr.delay_id) AS incident_count,
    AVG(dr.duration_mins) AS avg_delay_duration_mins,
    SUM(dr.duration_mins) AS total_delay_mins_lost
FROM delay_records dr
GROUP BY dr.delay_reason;

-- 4. Customer Profitability View
-- Purpose: Calculate average revenue per shipment by customer tier and industry.
CREATE OR REPLACE VIEW vw_customer_profitability AS
SELECT 
    c.customer_tier,
    c.industry_type,
    COUNT(s.shipment_id) AS total_volume,
    SUM(rr.amount_billed) AS total_revenue,
    AVG(rr.amount_billed) AS avg_revenue_per_shipment
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY c.customer_tier, c.industry_type;

-- 5. Vehicle Utilization View
-- Purpose: Measures payload efficiency (Are we hauling empty trucks?).
CREATE OR REPLACE VIEW vw_vehicle_utilization AS
SELECT 
    v.vehicle_number,
    v.vehicle_type,
    v.capacity_kg,
    AVG(s.shipment_weight_kg) AS avg_payload_kg,
    (AVG(s.shipment_weight_kg) / v.capacity_kg) * 100 AS utilization_percentage
FROM vehicles v
JOIN shipments s ON v.vehicle_id = s.vehicle_id
GROUP BY v.vehicle_number, v.vehicle_type, v.capacity_kg;

-- 6. Top Customers View
CREATE OR REPLACE VIEW vw_top_customers AS
SELECT 
    c.company_name,
    c.industry_type,
    COUNT(s.shipment_id) AS total_shipments,
    SUM(rr.amount_billed) AS total_revenue
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY c.company_name, c.industry_type
ORDER BY total_revenue DESC;

-- 7. Monthly KPI Summary View
CREATE OR REPLACE VIEW vw_monthly_kpi_summary AS
SELECT 
    TO_CHAR(s.dispatch_date, 'YYYY-MM') AS dispatch_month,
    COUNT(s.shipment_id) AS total_shipments,
    SUM(rr.amount_billed) AS total_revenue,
    SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(s.shipment_id) * 100 AS delay_percentage
FROM shipments s
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY TO_CHAR(s.dispatch_date, 'YYYY-MM');

-- 8. Driver Performance View
CREATE OR REPLACE VIEW vw_driver_performance AS
SELECT 
    d.driver_name,
    d.experience_years,
    d.performance_rating,
    COUNT(s.shipment_id) AS total_trips,
    SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END) AS total_delays
FROM drivers d
JOIN shipments s ON d.driver_id = s.driver_id
GROUP BY d.driver_name, d.experience_years, d.performance_rating;

-- 9. Route Risk Analysis View
CREATE OR REPLACE VIEW vw_route_risk_analysis AS
SELECT 
    r.source_city,
    r.destination_city,
    r.distance_km,
    (SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(s.shipment_id)) * 100 AS historical_delay_probability,
    MAX(dr.duration_mins) AS max_delay_suffered_mins
FROM routes r
JOIN shipments s ON r.route_id = s.route_id
LEFT JOIN delay_records dr ON s.shipment_id = dr.shipment_id
GROUP BY r.source_city, r.destination_city, r.distance_km;

-- 10. Revenue Leakage View
-- Purpose: Identifies shipments where heavy payload was billed extremely low (potential fraud/error).
CREATE OR REPLACE VIEW vw_revenue_leakage AS
SELECT 
    s.shipment_id,
    s.shipment_weight_kg,
    rr.amount_billed,
    (rr.amount_billed / s.shipment_weight_kg) AS revenue_per_kg
FROM shipments s
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
WHERE s.shipment_weight_kg > 10000 
  AND (rr.amount_billed / s.shipment_weight_kg) < 1.5; -- Threshold for suspicious billing

-- 11. Logistics Health Score View
-- Purpose: Live Executive Metric combining On-Time %, Utilization, and Revenue.
CREATE OR REPLACE VIEW vw_logistics_health_score AS
WITH metrics AS (
    SELECT 
        (1.0 - (SUM(CASE WHEN shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(*))) * 100 AS on_time_score,
        AVG(s.shipment_weight_kg / v.capacity_kg) * 100 AS utilization_score
    FROM shipments s
    JOIN vehicles v ON s.vehicle_id = v.vehicle_id
    WHERE s.dispatch_date >= CURRENT_DATE - INTERVAL '30 days'
)
SELECT 
    ROUND(on_time_score, 2) AS on_time_index,
    ROUND(utilization_score, 2) AS utilization_index,
    -- Calculation Logic: 60% Weight to On-Time, 40% Weight to Asset Utilization
    ROUND((on_time_score * 0.6) + (utilization_score * 0.4), 2) AS final_health_score
FROM metrics;
