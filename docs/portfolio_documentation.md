# Portfolio Documentation
**Project:** Jai Logistics Command Center

This document provides ready-to-use content for your Resume, GitHub README, and Data Analyst / ML Engineer interviews.

---

## 1. Resume Project Description

**Data Analyst / Data Engineer (Capstone Project)** | *Jai Logistics Command Center*
*   **Tech Stack:** Python (Pandas, Scikit-Learn), PostgreSQL, Power BI, DAX
*   Architected an end-to-end logistics analytics pipeline, generating a synthetic 100,000-record Star Schema database modeling complex supply chain physics (seasonality, payload ratios, route risk).
*   Developed a robust PostgreSQL analytics layer containing 11 production views, 30+ advanced window function queries (`LAG()`, `RANK()`), and automated PL/pgSQL stored procedures.
*   Designed a 3-page Power BI Executive Command Center featuring a custom 'Logistics Health Score' DAX composite metric, enabling leadership to track On-Time Delivery vs Asset Utilization in real-time.
*   Trained and deployed a Random Forest classification model (`scikit-learn`) to predict SLA breaches based on weather and dispatch telemetry, creating a 3-tier 'At-Risk' scoring framework for preventative hub interventions.

---

## 2. GitHub README Content

### 🚛 Jai Logistics Command Center: Monitor. Predict. Optimize.
A comprehensive end-to-end data analytics and machine learning portfolio project demonstrating enterprise-level data engineering, SQL analytics, BI dashboarding, and predictive modeling in the logistics domain.

#### 🎯 Business Objective
Logistics companies suffer from "Revenue Leakage" when high-value clients churn due to unforeseen delivery delays (SLA breaches). This project aims to track historical delays using **Power BI** and proactively flag high-risk shipments using a **Scikit-Learn Machine Learning** classification model before the truck even leaves the hub.

#### 🛠️ Architecture
1.  **Synthetic Data Generation (Python):** 100k highly realistic shipment records generated with deterministic business rules (Monsoon impact, Fleet Age, Overloading).
2.  **Relational Database (PostgreSQL):** Star Schema design with strict referential integrity, B-Tree indexes, and 30+ complex analytical queries demonstrating CTEs and Window Functions.
3.  **Visualization (Power BI):** 3 fully interactive dashboards featuring drill-throughs, custom tooltips, and complex DAX measures.
4.  **Predictive Engine (Python/ML):** A Random Forest classifier trained to predict `is_delayed` utilizing class-weight balancing for the imbalanced dataset.

---

## 3. Interview Explanations

### The 2-Minute Pitch (The "Tell me about a project" Question)
"For my capstone, I built the Jai Logistics Command Center. It's an end-to-end data pipeline targeting SLA breaches in supply chains. I used Python to engineer 100,000 shipment records with realistic logistics physics, loaded it into a PostgreSQL Star Schema, and built an interactive Power BI dashboard for executive monitoring. The most impactful feature was a Random Forest Machine Learning model I trained to predict which shipments were most likely to be delayed based on route distance, payload weight, and driver experience. This allowed me to create a 'Risk Tier' system that operations managers could use to proactively swap drivers or trucks to save the delivery SLA."

### The 5-Minute Technical Dive (The "What was the hardest part?" Question)
"The most challenging aspect was preventing **Data Leakage** during the Machine Learning phase. When I initially looked at the shipment data, it had columns like `delay_reason` and `actual_delivery_date`. If I fed those into the model, it would achieve 100% accuracy because it was looking into the future! I had to carefully engineer the pipeline to drop any post-dispatch telemetry. I also realized the dataset was highly imbalanced—only 20% of shipments were delayed. Standard logistic regression failed here, so I implemented a Random Forest classifier using `class_weight='balanced'` and evaluated it using the ROC-AUC score and the F1-score rather than pure accuracy. On the SQL side, managing performance for the 100k rows required me to explicitly design B-Tree indexes on the foreign keys and dispatch dates, drastically reducing query execution time on my complex CTEs."

### The 10-Minute Deep Dive (The "Walk me through the architecture" Question)
*Focus on the flow of data:*
1.  **Generation:** Explain how you used `numpy` vectorized operations to instantly apply business rules (like +30% delay risk during monsoon months) across 100,000 rows.
2.  **Storage:** Explain the Star Schema. *Fact_Shipments* in the center, surrounded by *Dim_Customers* and *Dim_Vehicles*. Mention your use of `PL/pgSQL` stored procedures to run `UPSERT` commands for monthly KPI generation.
3.  **Visualization:** Explain your DAX architecture. Specifically highlight the *Logistics Health Score*, explaining how you weighted On-Time Delivery at 50%, Asset Utilization at 30%, and Revenue Growth at 20% into a single gauge metric.
4.  **Actionable Insight:** Summarize that data is useless unless it drives action. The ML model outputs a probability score from 0 to 1. Shipments scoring $>0.70$ are flagged "High Risk". In a real-world scenario, this triggers an automated email to the Hub Manager, who can look at the Power BI Decomposition Tree, see that the risk is driven by an overloaded truck, and split the shipment into two LCVs to guarantee the SLA is met.
