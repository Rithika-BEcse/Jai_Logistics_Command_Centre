# config.py
# Constants and configurations for synthetic data generation

NUM_CUSTOMERS = 500
NUM_VEHICLES = 300
NUM_DRIVERS = 350
NUM_ROUTES = 50
NUM_SHIPMENTS = 100000

START_DATE = '2024-01-01'
END_DATE = '2025-12-31'

INDUSTRIES = ['Manufacturing', 'Steel', 'Automobile', 'Retail', 'E-Commerce', 'FMCG', 'Construction']
TIERS = ['Platinum', 'Gold', 'Silver']
TIER_WEIGHTS = [0.15, 0.35, 0.50]  # Distribution of tiers

VEHICLE_TYPES = ['HCV', 'MCV', 'LCV', 'EV']
VEHICLE_WEIGHTS = [0.45, 0.30, 0.20, 0.05]

CITIES = ['Chennai', 'Bangalore', 'Hyderabad', 'Mumbai', 'Delhi', 'Pune', 'Kolkata', 'Ahmedabad', 'Jaipur', 'Lucknow']

BASE_FREIGHT_RATE_KM = 40.0
WEIGHT_RATE_KG = 2.5
