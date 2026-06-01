import pandas as pd
import numpy as np
import random
import uuid
import config
from datetime import timedelta

def generate_transactions(n, customers_df, vehicles_df, drivers_df, routes_df):
    np.random.seed(42)
    random.seed(42)
    
    # 1. Base assignment
    print("  -> Creating base dataframe...")
    shipments = pd.DataFrame({'shipment_id': [f"AWB-{uuid.uuid4().hex[:8].upper()}" for _ in range(n)]})
    
    shipments['customer_id'] = np.random.choice(customers_df['customer_id'], n)
    shipments['route_id'] = np.random.choice(routes_df['route_id'], n)
    shipments['vehicle_id'] = np.random.choice(vehicles_df['vehicle_id'], n)
    shipments['driver_id'] = np.random.choice(drivers_df['driver_id'], n)
    
    print("  -> Merging dimensions...")
    df = shipments.merge(customers_df[['customer_id', 'industry_type', 'customer_tier']], on='customer_id', how='left')
    df = df.merge(routes_df[['route_id', 'distance_km', 'avg_travel_time_hrs', 'toll_cost_inr', 'source_city', 'destination_city']], on='route_id', how='left')
    df = df.merge(vehicles_df[['vehicle_id', 'capacity_kg', 'vehicle_type', 'purchase_year']], on='vehicle_id', how='left')
    df = df.merge(drivers_df[['driver_id', 'experience_years', 'performance_rating']], on='driver_id', how='left')
    
    # Physics Rules
    print("  -> Applying Physics Rules...")
    df['shipment_weight_kg'] = df['capacity_kg'] * np.random.uniform(0.4, 1.0, n)
    mask_heavy = df['industry_type'].isin(['Steel', 'Construction'])
    df.loc[mask_heavy, 'shipment_weight_kg'] = df.loc[mask_heavy, 'capacity_kg'] * np.random.uniform(0.85, 1.0, mask_heavy.sum())
    df['shipment_weight_kg'] = df['shipment_weight_kg'].round(2)
    
    # Dates
    print("  -> Generating Dates...")
    start_ts = pd.to_datetime(config.START_DATE).value // 10**9
    end_ts = pd.to_datetime(config.END_DATE).value // 10**9
    random_ts = np.random.randint(start_ts, end_ts, n)
    df['booking_date'] = pd.to_datetime(random_ts, unit='s')
    
    dispatch_delay_hours = np.where(df['customer_tier'] == 'Platinum', np.random.uniform(1, 4, n), np.random.uniform(4, 12, n))
    df['dispatch_date'] = df['booking_date'] + pd.to_timedelta(dispatch_delay_hours, unit='h')
    
    buffer = np.where(df['industry_type'] == 'E-Commerce', 1.05, 1.10)
    df['expected_delivery_date'] = df['dispatch_date'] + pd.to_timedelta(df['avg_travel_time_hrs'] * buffer, unit='h')
    
    # Delay Engine
    print("  -> Running Delay Engine...")
    df['base_risk'] = 0.05
    df.loc[df['destination_city'] == 'Delhi', 'base_risk'] += 0.15
    df.loc[df['distance_km'] < 200, 'base_risk'] -= 0.04
    df.loc[df['distance_km'] > 1000, 'base_risk'] += 0.10
    df.loc[df['experience_years'] < 2, 'base_risk'] += 0.10
    df.loc[df['performance_rating'] > 4.5, 'base_risk'] -= 0.05
    df.loc[df['purchase_year'] < 2017, 'base_risk'] += 0.15
    df.loc[(df['shipment_weight_kg'] / df['capacity_kg']) > 0.95, 'base_risk'] += 0.10
    
    dispatch_month = df['dispatch_date'].dt.month
    df.loc[dispatch_month.isin([7, 8, 9]), 'base_risk'] += 0.30
    df.loc[(dispatch_month.isin([12, 1])) & (df['destination_city'].isin(['Delhi', 'Jaipur', 'Lucknow'])), 'base_risk'] += 0.25
    df.loc[dispatch_month.isin([10, 11]), 'base_risk'] += 0.15
    
    df['roll'] = np.random.uniform(0, 1, n)
    df['is_delayed'] = df['roll'] < df['base_risk']
    
    df['delay_duration_mins'] = 0
    df['delay_reason'] = 'None'
    
    delayed_mask = df['is_delayed']
    n_delayed = delayed_mask.sum()
    
    delay_types = np.random.choice(['Minor', 'Major'], p=[0.75, 0.25], size=n_delayed)
    minor_durations = np.random.randint(60, 480, size=n_delayed)
    major_durations = np.random.randint(720, 2880, size=n_delayed)
    
    df.loc[delayed_mask, 'delay_duration_mins'] = np.where(delay_types == 'Minor', minor_durations, major_durations)
    
    reasons_minor = ['Traffic', 'Hub Congestion', 'City Entry Restriction', 'Driver Error']
    reasons_major = ['Vehicle Breakdown', 'Severe Weather', 'Accident']
    df.loc[delayed_mask, 'delay_reason'] = np.where(delay_types == 'Minor', 
                                                    np.random.choice(reasons_minor, size=n_delayed),
                                                    np.random.choice(reasons_major, size=n_delayed))
    
    mask_old_major = delayed_mask & (df['purchase_year'] < 2017) & (df['delay_duration_mins'] >= 720)
    df.loc[mask_old_major, 'delay_reason'] = 'Vehicle Breakdown'
    
    # Actual delivery
    on_time_mask = ~delayed_mask
    early_mins = np.random.randint(0, 120, size=on_time_mask.sum())
    df.loc[on_time_mask, 'actual_delivery_date'] = df.loc[on_time_mask, 'expected_delivery_date'] - pd.to_timedelta(early_mins, unit='m')
    df.loc[delayed_mask, 'actual_delivery_date'] = df.loc[delayed_mask, 'expected_delivery_date'] + pd.to_timedelta(df.loc[delayed_mask, 'delay_duration_mins'], unit='m')
    
    df['shipment_status'] = 'Delivered'
    df.loc[delayed_mask, 'shipment_status'] = 'Delayed'
    
    # Revenue Engine
    print("  -> Running Revenue Engine...")
    base_freight = df['distance_km'] * config.BASE_FREIGHT_RATE_KM
    weight_charge = df['shipment_weight_kg'] * config.WEIGHT_RATE_KG
    subtotal = base_freight + weight_charge
    
    vehicle_multiplier = df['vehicle_type'].map({'HCV': 1.5, 'MCV': 1.2, 'LCV': 1.0, 'EV': 1.1})
    industry_premium = df['industry_type'].map({'E-Commerce': 1.2}).fillna(1.0)
    tier_discount = df['customer_tier'].map({'Platinum': 0.88, 'Gold': 0.95, 'Silver': 1.0})
    
    df['shipment_value_inr'] = (subtotal * vehicle_multiplier * industry_premium) * tier_discount
    df.loc[df['distance_km'] > 1000, 'shipment_value_inr'] *= 1.10
    df.loc[df['shipment_weight_kg'] > 20000, 'shipment_value_inr'] += 5000
    
    penalty_mask = (df['customer_tier'] == 'Platinum') & (df['delay_duration_mins'] > 1440)
    df.loc[penalty_mask, 'shipment_value_inr'] *= 0.90
    df['shipment_value_inr'] = df['shipment_value_inr'].round(2)
    
    df['payment_status'] = np.random.choice(['Paid', 'Pending'], p=[0.8, 0.2], size=n)
    ecom_mask = df['industry_type'] == 'E-Commerce'
    df.loc[ecom_mask, 'payment_status'] = np.random.choice(['Paid', 'Pending'], p=[0.95, 0.05], size=ecom_mask.sum())
    
    # Outputs
    print("  -> Preparing final datasets...")
    shipments_out = df[['shipment_id', 'customer_id', 'route_id', 'vehicle_id', 'driver_id', 
                        'shipment_weight_kg', 'shipment_value_inr', 'booking_date', 'dispatch_date', 
                        'expected_delivery_date', 'actual_delivery_date', 'shipment_status']]
    
    revenue_records = pd.DataFrame({
        'revenue_id': [f"REV-{uuid.uuid4().hex[:8].upper()}" for _ in range(n)],
        'shipment_id': df['shipment_id'],
        'amount_billed': df['shipment_value_inr'],
        'payment_status': df['payment_status'],
        'date_billed': df['dispatch_date'] + pd.to_timedelta(1, unit='D')
    })
    
    delay_records = pd.DataFrame({
        'delay_id': [f"DLY-{uuid.uuid4().hex[:8].upper()}" for _ in range(n)],
        'shipment_id': df['shipment_id'],
        'delay_reason': df['delay_reason'],
        'duration_mins': df['delay_duration_mins']
    })
    
    return shipments_out, revenue_records, delay_records
