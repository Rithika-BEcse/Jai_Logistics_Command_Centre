-- 04_business_queries.sql
-- 15+ Standard Business Analytics Queries

/* =========================================================
   REVENUE ANALYTICS
========================================================= */

-- 1. Top 10 Customers by Revenue (Business Insight: Identify VIP clients for Key Account Management)
SELECT c.company_name, SUM(rr.amount_billed) AS total_revenue
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY c.company_name
ORDER BY total_revenue DESC LIMIT 10;

-- 2. Revenue by Route (Business Insight: Identify the most lucrative geographical lanes)
SELECT r.source_city, r.destination_city, SUM(rr.amount_billed) AS total_revenue
FROM routes r
JOIN shipments s ON r.route_id = s.route_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY r.source_city, r.destination_city
ORDER BY total_revenue DESC;

-- 3. Revenue by Industry Type (Business Insight: Determine structural market dependence)
SELECT c.industry_type, SUM(rr.amount_billed) AS total_revenue
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY c.industry_type
ORDER BY total_revenue DESC;

-- 4. Outstanding Pending Revenue (Business Insight: Cash flow monitoring)
SELECT c.company_name, SUM(rr.amount_billed) AS pending_amount
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
WHERE rr.payment_status = 'Pending'
GROUP BY c.company_name
ORDER BY pending_amount DESC;

/* =========================================================
   OPERATIONS ANALYTICS
========================================================= */

-- 5. Delay Trends by Month (Business Insight: Visualize the impact of Monsoon/Winter seasonality)
SELECT TO_CHAR(dispatch_date, 'YYYY-MM') AS dispatch_month, 
       SUM(CASE WHEN shipment_status = 'Delayed' THEN 1 ELSE 0 END) AS delayed_count,
       COUNT(*) AS total_count
FROM shipments
GROUP BY TO_CHAR(dispatch_date, 'YYYY-MM')
ORDER BY dispatch_month;

-- 6. Top 5 Worst Delay Reasons (Business Insight: Where to focus operational improvement)
SELECT delay_reason, COUNT(*) AS occurrence_count, SUM(duration_mins) AS total_minutes_lost
FROM delay_records
GROUP BY delay_reason
ORDER BY occurrence_count DESC LIMIT 5;

-- 7. Hub Bottlenecks (Business Insight: Identify cities where dispatches are consistently late)
SELECT r.source_city, AVG(EXTRACT(EPOCH FROM (s.dispatch_date - s.booking_date))/3600) AS avg_hub_detention_hrs
FROM shipments s
JOIN routes r ON s.route_id = r.route_id
GROUP BY r.source_city
ORDER BY avg_hub_detention_hrs DESC;

-- 8. E-Commerce SLA Breaches (Business Insight: Measure performance against strict retail SLAs)
SELECT c.company_name, COUNT(*) AS delayed_deliveries
FROM shipments s
JOIN customers c ON s.customer_id = c.customer_id
WHERE c.industry_type = 'E-Commerce' AND s.shipment_status = 'Delayed'
GROUP BY c.company_name
ORDER BY delayed_deliveries DESC;

/* =========================================================
   FLEET ANALYTICS
========================================================= */

-- 9. Vehicle Type Utilization (Business Insight: Are we buying the right trucks?)
SELECT v.vehicle_type, COUNT(s.shipment_id) AS total_trips, AVG(s.shipment_weight_kg) AS avg_payload
FROM vehicles v
JOIN shipments s ON v.vehicle_id = s.vehicle_id
GROUP BY v.vehicle_type;

-- 10. Aging Fleet Risk (Business Insight: Correlate truck age with major breakdown delays)
SELECT v.purchase_year, COUNT(dr.delay_id) AS breakdown_count
FROM vehicles v
JOIN shipments s ON v.vehicle_id = s.vehicle_id
JOIN delay_records dr ON s.shipment_id = dr.shipment_id
WHERE dr.delay_reason = 'Vehicle Breakdown'
GROUP BY v.purchase_year
ORDER BY v.purchase_year ASC;

-- 11. Overloaded Truck Penalty (Business Insight: Prove that payload > 95% causes delays)
SELECT 
    CASE WHEN s.shipment_weight_kg / v.capacity_kg > 0.95 THEN 'Overloaded (>95%)' ELSE 'Normal (<95%)' END AS load_status,
    (SUM(CASE WHEN s.shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100 AS delay_rate
FROM shipments s
JOIN vehicles v ON s.vehicle_id = v.vehicle_id
GROUP BY load_status;

/* =========================================================
   CUSTOMER ANALYTICS
========================================================= */

-- 12. Customer Tier Count (Business Insight: Market segmentation overview)
SELECT customer_tier, COUNT(*) AS total_customers
FROM customers
GROUP BY customer_tier;

-- 13. High-Value / High-Risk Customers (Business Insight: Platinum clients suffering multiple delays)
SELECT c.company_name, COUNT(dr.delay_id) AS delays_suffered
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN delay_records dr ON s.shipment_id = dr.shipment_id
WHERE c.customer_tier = 'Platinum'
GROUP BY c.company_name
HAVING COUNT(dr.delay_id) > 5
ORDER BY delays_suffered DESC;

-- 14. Revenue per Kilometer by Industry (Business Insight: Pricing power analysis)
SELECT c.industry_type, SUM(rr.amount_billed) / SUM(r.distance_km) AS yield_per_km
FROM shipments s
JOIN customers c ON s.customer_id = c.customer_id
JOIN routes r ON s.route_id = r.route_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
GROUP BY c.industry_type
ORDER BY yield_per_km DESC;

-- 15. The "Cost-To-Serve" Matrix (Business Insight: Revenue vs Delays caused by customer loading)
SELECT c.company_name, SUM(rr.amount_billed) AS total_revenue, AVG(dr.duration_mins) AS avg_delay_mins
FROM customers c
JOIN shipments s ON c.customer_id = s.customer_id
JOIN revenue_records rr ON s.shipment_id = rr.shipment_id
LEFT JOIN delay_records dr ON s.shipment_id = dr.shipment_id
GROUP BY c.company_name
ORDER BY total_revenue DESC;
