-- 06_stored_procedures.sql
-- PL/pgSQL Stored Procedures for Automated Aggregations

-- Note: In a production environment, these procedures would be scheduled 
-- via pg_cron or Apache Airflow to run on the 1st of every month.

-- Create summary tables to store the results
CREATE TABLE IF NOT EXISTS monthly_kpi_summary (
    summary_month VARCHAR(7) PRIMARY KEY,
    total_revenue DECIMAL(15, 2),
    total_shipments INT,
    on_time_delivery_pct DECIMAL(5, 2),
    vehicle_utilization_pct DECIMAL(5, 2),
    health_score DECIMAL(5, 2),
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS monthly_delay_summary (
    summary_month VARCHAR(7),
    delay_reason VARCHAR(100),
    incident_count INT,
    total_mins_lost INT,
    PRIMARY KEY (summary_month, delay_reason)
);

-- 1. Procedure: Generate Monthly KPI Summary
CREATE OR REPLACE PROCEDURE sp_generate_monthly_kpi(target_month VARCHAR(7))
LANGUAGE plpgsql
AS $$
DECLARE
    v_revenue DECIMAL(15, 2);
    v_shipments INT;
    v_on_time_pct DECIMAL(5, 2);
    v_utilization DECIMAL(5, 2);
    v_health DECIMAL(5, 2);
BEGIN
    -- Calculate Revenue
    SELECT COALESCE(SUM(shipment_value_inr), 0) INTO v_revenue
    FROM shipments
    WHERE TO_CHAR(dispatch_date, 'YYYY-MM') = target_month;

    -- Calculate Shipments & On-Time %
    SELECT 
        COUNT(*),
        (1.0 - (SUM(CASE WHEN shipment_status = 'Delayed' THEN 1 ELSE 0 END)::DECIMAL / NULLIF(COUNT(*), 0))) * 100
    INTO v_shipments, v_on_time_pct
    FROM shipments
    WHERE TO_CHAR(dispatch_date, 'YYYY-MM') = target_month;

    -- Calculate Utilization %
    SELECT 
        AVG(s.shipment_weight_kg / v.capacity_kg) * 100 INTO v_utilization
    FROM shipments s
    JOIN vehicles v ON s.vehicle_id = v.vehicle_id
    WHERE TO_CHAR(s.dispatch_date, 'YYYY-MM') = target_month;

    -- Calculate Health Score (60% OTD, 40% Util)
    v_health := (COALESCE(v_on_time_pct, 0) * 0.6) + (COALESCE(v_utilization, 0) * 0.4);

    -- Upsert the record
    INSERT INTO monthly_kpi_summary 
        (summary_month, total_revenue, total_shipments, on_time_delivery_pct, vehicle_utilization_pct, health_score)
    VALUES 
        (target_month, v_revenue, v_shipments, v_on_time_pct, v_utilization, v_health)
    ON CONFLICT (summary_month) 
    DO UPDATE SET 
        total_revenue = EXCLUDED.total_revenue,
        total_shipments = EXCLUDED.total_shipments,
        on_time_delivery_pct = EXCLUDED.on_time_delivery_pct,
        vehicle_utilization_pct = EXCLUDED.vehicle_utilization_pct,
        health_score = EXCLUDED.health_score,
        last_updated = CURRENT_TIMESTAMP;

    RAISE NOTICE 'Monthly KPI generated for %', target_month;
END;
$$;

-- 2. Procedure: Summarize Delays
CREATE OR REPLACE PROCEDURE sp_summarize_delays(target_month VARCHAR(7))
LANGUAGE plpgsql
AS $$
BEGIN
    -- Clear existing data for the month to allow re-runs
    DELETE FROM monthly_delay_summary WHERE summary_month = target_month;

    -- Insert aggregated delay data
    INSERT INTO monthly_delay_summary (summary_month, delay_reason, incident_count, total_mins_lost)
    SELECT 
        TO_CHAR(s.dispatch_date, 'YYYY-MM'),
        dr.delay_reason,
        COUNT(dr.delay_id),
        SUM(dr.duration_mins)
    FROM delay_records dr
    JOIN shipments s ON dr.shipment_id = s.shipment_id
    WHERE TO_CHAR(s.dispatch_date, 'YYYY-MM') = target_month
    GROUP BY TO_CHAR(s.dispatch_date, 'YYYY-MM'), dr.delay_reason;

    RAISE NOTICE 'Delay summary generated for %', target_month;
END;
$$;

-- Example Execution:
-- CALL sp_generate_monthly_kpi('2024-06');
-- CALL sp_summarize_delays('2024-06');
