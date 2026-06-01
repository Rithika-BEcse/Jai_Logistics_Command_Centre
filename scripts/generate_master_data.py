import pandas as pd
import numpy as np
from faker import Faker
import random
import uuid
import config

fake = Faker('en_IN')
Faker.seed(42)
np.random.seed(42)
random.seed(42)

def generate_customers(n):
    customers = []
    for _ in range(n):
        customers.append({
            'customer_id': f"CUST-{uuid.uuid4().hex[:8].upper()}",
            'company_name': fake.company(),
            'industry_type': np.random.choice(config.INDUSTRIES),
            'contact_person': fake.name(),
            'city': np.random.choice(config.CITIES),
            'state': fake.state(),
            'customer_since': fake.date_between(start_date='-5y', end_date='today').isoformat(),
            'customer_tier': np.random.choice(config.TIERS, p=config.TIER_WEIGHTS)
        })
    return pd.DataFrame(customers)

def generate_vehicles(n):
    vehicles = []
    for _ in range(n):
        v_type = np.random.choice(config.VEHICLE_TYPES, p=config.VEHICLE_WEIGHTS)
        if v_type == 'HCV':
            capacity = random.randint(15000, 35000)
            fuel = 'Diesel'
        elif v_type == 'MCV':
            capacity = random.randint(5000, 14999)
            fuel = np.random.choice(['Diesel', 'CNG'], p=[0.8, 0.2])
        elif v_type == 'LCV':
            capacity = random.randint(1000, 4999)
            fuel = np.random.choice(['Diesel', 'CNG'], p=[0.6, 0.4])
        else: # EV
            capacity = random.randint(500, 2000)
            fuel = 'EV'
            
        vehicles.append({
            'vehicle_id': f"VEH-{uuid.uuid4().hex[:8].upper()}",
            'vehicle_number': f"{fake.license_plate().replace(' ', '-')}",
            'vehicle_type': v_type,
            'capacity_kg': capacity,
            'fuel_type': fuel,
            'purchase_year': random.randint(2015, 2024),
            'status': np.random.choice(['Active', 'Maintenance'], p=[0.9, 0.1])
        })
    return pd.DataFrame(vehicles)

def generate_drivers(n, vehicle_ids):
    drivers = []
    for i in range(n):
        exp = random.randint(1, 15)
        # Higher experience often means better rating
        rating_base = 3.0 + (exp / 15.0) * 1.5
        rating = min(5.0, round(random.gauss(rating_base, 0.5), 1))
        rating = max(1.0, rating)
        
        drivers.append({
            'driver_id': f"DRV-{uuid.uuid4().hex[:8].upper()}",
            'driver_name': fake.name(),
            'license_number': f"DL-{random.randint(1000000, 9999999)}",
            'experience_years': exp,
            'assigned_vehicle_id': np.random.choice(vehicle_ids) if vehicle_ids else None,
            'contact_number': fake.phone_number(),
            'performance_rating': rating
        })
    return pd.DataFrame(drivers)

def generate_routes(n):
    routes = []
    # Ensure some standard routes
    standard_routes = [
        ('Chennai', 'Bangalore', 350, 7.5, 1200),
        ('Chennai', 'Hyderabad', 630, 12.0, 2100),
        ('Chennai', 'Mumbai', 1330, 24.0, 4500),
        ('Chennai', 'Delhi', 2200, 45.0, 7000),
        ('Bangalore', 'Pune', 840, 15.0, 2800)
    ]
    
    for i in range(n):
        if i < len(standard_routes):
            src, dst, dist, time, toll = standard_routes[i]
        else:
            src = np.random.choice(config.CITIES)
            dst = np.random.choice([c for c in config.CITIES if c != src])
            # Fake distance based on cities (rough estimate)
            dist = random.randint(100, 2500)
            time = round(dist / random.uniform(40, 60), 1)
            toll = round(dist * random.uniform(1.5, 3.5), 0)
            
        routes.append({
            'route_id': f"RT-{src[:3].upper()}-{dst[:3].upper()}-{random.randint(10,99)}",
            'source_city': src,
            'destination_city': dst,
            'distance_km': dist,
            'avg_travel_time_hrs': time,
            'toll_cost_inr': toll
        })
    # Drop duplicates by source and dest
    df = pd.DataFrame(routes).drop_duplicates(subset=['source_city', 'destination_city']).reset_index(drop=True)
    # Ensure we get n routes (if some were duplicates, just append random ones)
    while len(df) < n:
        src = np.random.choice(config.CITIES)
        dst = np.random.choice([c for c in config.CITIES if c != src])
        dist = random.randint(100, 2500)
        time = round(dist / random.uniform(40, 60), 1)
        toll = round(dist * random.uniform(1.5, 3.5), 0)
        new_route = pd.DataFrame([{
            'route_id': f"RT-{src[:3].upper()}-{dst[:3].upper()}-{random.randint(10,99)}",
            'source_city': src,
            'destination_city': dst,
            'distance_km': dist,
            'avg_travel_time_hrs': time,
            'toll_cost_inr': toll
        }])
        df = pd.concat([df, new_route], ignore_index=True).drop_duplicates(subset=['source_city', 'destination_city']).reset_index(drop=True)
    
    # Trim if over n
    return df.head(n)
