-- 01_schema.sql
-- Jai Logistics Command Center Database Schema

-- 1. Customers Table
CREATE TABLE customers (
    customer_id VARCHAR(50) PRIMARY KEY,
    company_name VARCHAR(100) NOT NULL,
    industry_type VARCHAR(50),
    contact_person VARCHAR(100),
    city VARCHAR(50),
    state VARCHAR(50),
    customer_since DATE,
    customer_tier VARCHAR(20) CHECK (customer_tier IN ('Platinum', 'Gold', 'Silver'))
);

-- 2. Vehicles Table
CREATE TABLE vehicles (
    vehicle_id VARCHAR(50) PRIMARY KEY,
    vehicle_number VARCHAR(20) UNIQUE NOT NULL,
    vehicle_type VARCHAR(20) CHECK (vehicle_type IN ('HCV', 'MCV', 'LCV', 'EV')),
    capacity_kg DECIMAL(10, 2) NOT NULL CHECK (capacity_kg > 0),
    fuel_type VARCHAR(20),
    purchase_year INT CHECK (purchase_year >= 2000),
    status VARCHAR(20) DEFAULT 'Active'
);

-- 3. Drivers Table
CREATE TABLE drivers (
    driver_id VARCHAR(50) PRIMARY KEY,
    driver_name VARCHAR(100) NOT NULL,
    license_number VARCHAR(50) UNIQUE NOT NULL,
    experience_years INT CHECK (experience_years >= 0),
    assigned_vehicle_id VARCHAR(50),
    contact_number VARCHAR(20),
    performance_rating DECIMAL(3, 2) CHECK (performance_rating BETWEEN 1.00 AND 5.00),
    FOREIGN KEY (assigned_vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE SET NULL
);

-- 4. Routes Table
CREATE TABLE routes (
    route_id VARCHAR(50) PRIMARY KEY,
    source_city VARCHAR(50) NOT NULL,
    destination_city VARCHAR(50) NOT NULL,
    distance_km INT CHECK (distance_km > 0),
    avg_travel_time_hrs DECIMAL(6, 2) CHECK (avg_travel_time_hrs > 0),
    toll_cost_inr DECIMAL(10, 2) DEFAULT 0
);

-- 5. Shipments Table (Core Fact Table)
CREATE TABLE shipments (
    shipment_id VARCHAR(50) PRIMARY KEY,
    customer_id VARCHAR(50) NOT NULL,
    route_id VARCHAR(50) NOT NULL,
    vehicle_id VARCHAR(50) NOT NULL,
    driver_id VARCHAR(50) NOT NULL,
    shipment_weight_kg DECIMAL(10, 2) NOT NULL CHECK (shipment_weight_kg > 0),
    shipment_value_inr DECIMAL(12, 2) NOT NULL CHECK (shipment_value_inr >= 0),
    booking_date TIMESTAMP NOT NULL,
    dispatch_date TIMESTAMP NOT NULL,
    expected_delivery_date TIMESTAMP NOT NULL,
    actual_delivery_date TIMESTAMP,
    shipment_status VARCHAR(20) DEFAULT 'Booked',
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (route_id) REFERENCES routes(route_id),
    FOREIGN KEY (vehicle_id) REFERENCES vehicles(vehicle_id),
    FOREIGN KEY (driver_id) REFERENCES drivers(driver_id),
    CONSTRAINT chk_dispatch_after_booking CHECK (dispatch_date >= booking_date),
    CONSTRAINT chk_actual_after_dispatch CHECK (actual_delivery_date >= dispatch_date)
);

-- 6. Revenue Records Table
CREATE TABLE revenue_records (
    revenue_id VARCHAR(50) PRIMARY KEY,
    shipment_id VARCHAR(50) NOT NULL,
    amount_billed DECIMAL(12, 2) NOT NULL CHECK (amount_billed >= 0),
    payment_status VARCHAR(20) DEFAULT 'Pending' CHECK (payment_status IN ('Paid', 'Pending', 'Overdue', 'Disputed')),
    date_billed TIMESTAMP NOT NULL,
    FOREIGN KEY (shipment_id) REFERENCES shipments(shipment_id) ON DELETE CASCADE
);

-- 7. Delay Records Table
CREATE TABLE delay_records (
    delay_id VARCHAR(50) PRIMARY KEY,
    shipment_id VARCHAR(50) NOT NULL,
    delay_reason VARCHAR(100) NOT NULL,
    duration_mins INT NOT NULL CHECK (duration_mins >= 0),
    FOREIGN KEY (shipment_id) REFERENCES shipments(shipment_id) ON DELETE CASCADE
);

-- 8. Shipment Events Table (Tracking History)
CREATE TABLE shipment_events (
    event_id SERIAL PRIMARY KEY,
    shipment_id VARCHAR(50) NOT NULL,
    event_type VARCHAR(50) NOT NULL, -- e.g., 'Picked Up', 'In Transit', 'Hub Arrival', 'Delivered'
    location VARCHAR(100),
    event_timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    driver_id VARCHAR(50),
    vehicle_id VARCHAR(50),
    FOREIGN KEY (shipment_id) REFERENCES shipments(shipment_id) ON DELETE CASCADE,
    FOREIGN KEY (driver_id) REFERENCES drivers(driver_id),
    FOREIGN KEY (vehicle_id) REFERENCES vehicles(vehicle_id)
);
