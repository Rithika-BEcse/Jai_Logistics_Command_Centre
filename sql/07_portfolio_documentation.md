# SQL Portfolio Documentation
**Project:** Jai Logistics Command Center  
**Role:** Data Analyst / Data Engineer

This document outlines the advanced SQL concepts utilized in this project and translates them into real-world business value. It is designed to demonstrate competency to technical recruiters and hiring managers.

---

## 1. Relational Database Design (DDL)
**Files:** `01_schema.sql`, `02_indexes.sql`

*   **What was demonstrated:** Designed a fully normalized **Star Schema** with 1 Fact table (`shipments`) and 4 Dimension tables (`customers`, `vehicles`, `drivers`, `routes`).
*   **Business Problem Solved:** Ensures data integrity for 100,000+ records. By strictly enforcing Foreign Keys and `CHECK` constraints (e.g., `shipment_weight > 0`), we prevent "dirty data" from entering the BI reporting layer.
*   **Performance Optimization:** Explicitly created B-Tree indexes on temporal columns (`dispatch_date`) and Foreign Keys, reducing query execution time from full-table scans to sub-second Bitmap Heap Scans.

## 2. Advanced Window Functions
**File:** `05_advanced_sql.sql`

*   **`LAG()` and `LEAD()`:**
    *   *Usage:* Calculated **Month-over-Month (MoM) Revenue Growth** and predicted next month's volume.
    *   *Business Value:* Allows the Executive Management team to see if the company is growing or shrinking without needing external BI tools.
*   **`RANK()` and `DENSE_RANK()`:**
    *   *Usage:* Ranked the Top 3 customers within each Industry Type, and identified the absolute worst-performing routes by delay ratio.
    *   *Business Value:* Enables the Sales team to focus Key Account Management on VIP clients, and Ops to fix broken lanes.
*   **`NTILE()`:**
    *   *Usage:* Grouped drivers into quartiles based on their delay rates.
    *   *Business Value:* Used for HR performance reviews and bonus distributions.

## 3. Common Table Expressions (CTEs)
**File:** `05_advanced_sql.sql`

*   **What was demonstrated:** Used `WITH` clauses to break down highly complex, multi-step queries (e.g., isolating anomalies before joining to the main revenue table).
*   **Business Problem Solved:** The "Revenue Leakage" and "Golden Lane" queries use CTEs to isolate trucks hauling >15,000kg but billing less than expected. This helps the Finance team identify potential fraud or under-billing.

## 4. Complex Joins & Aggregations
**File:** `04_business_queries.sql`

*   **What was demonstrated:** Multi-table `INNER JOIN` and `LEFT JOIN` aggregations (`SUM`, `AVG`, `COUNT`).
*   **Business Problem Solved:** The "Cost-To-Serve Matrix" query joins Customers, Shipments, Revenue, and Delays to prove that some "High Revenue" clients actually cost the company money by constantly delaying trucks at their hubs.

## 5. Analytical Views for BI
**File:** `03_views.sql`

*   **What was demonstrated:** Created pre-aggregated, denormalized `VIEW` structures (`vw_revenue_analysis`, `vw_logistics_health_score`).
*   **Business Problem Solved:** Reduces the processing load on Power BI. Instead of Power BI having to join 5 tables and write complex DAX, it simply runs a `SELECT *` on the view. The **Logistics Health Score** view dynamically blends On-time %, Utilization, and Revenue into a single 0-100 metric for the CEO.

## 6. Procedural SQL (PL/pgSQL)
**File:** `06_stored_procedures.sql`

*   **What was demonstrated:** Wrote automated `Stored Procedures` utilizing variables and `UPSERT` logic (`ON CONFLICT DO UPDATE`).
*   **Business Problem Solved:** Automates the monthly ETL reporting process. Instead of an analyst manually running queries on the 1st of every month, `sp_generate_monthly_kpi()` compiles all data and stores a historical snapshot instantly.
