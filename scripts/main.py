import os
import config
from generate_master_data import generate_customers, generate_vehicles, generate_drivers, generate_routes
from generate_transactions import generate_transactions

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE_DIR, 'data')

def main():
    print("Initializing Data Generation...")
    os.makedirs(DATA_DIR, exist_ok=True)
    
    print(f"Generating {config.NUM_CUSTOMERS} Customers...")
    customers = generate_customers(config.NUM_CUSTOMERS)
    customers.to_csv(os.path.join(DATA_DIR, 'customers.csv'), index=False)
    
    print(f"Generating {config.NUM_VEHICLES} Vehicles...")
    vehicles = generate_vehicles(config.NUM_VEHICLES)
    vehicles.to_csv(os.path.join(DATA_DIR, 'vehicles.csv'), index=False)
    
    print(f"Generating {config.NUM_DRIVERS} Drivers...")
    drivers = generate_drivers(config.NUM_DRIVERS, vehicles['vehicle_id'].tolist())
    drivers.to_csv(os.path.join(DATA_DIR, 'drivers.csv'), index=False)
    
    print(f"Generating {config.NUM_ROUTES} Routes...")
    routes = generate_routes(config.NUM_ROUTES)
    routes.to_csv(os.path.join(DATA_DIR, 'routes.csv'), index=False)
    
    print(f"Generating {config.NUM_SHIPMENTS} Shipments, Revenue, and Delay records...")
    shipments, revenue, delays = generate_transactions(
        config.NUM_SHIPMENTS, 
        customers, 
        vehicles, 
        drivers, 
        routes
    )
    
    print("Saving transaction records...")
    shipments.to_csv(os.path.join(DATA_DIR, 'shipments.csv'), index=False)
    revenue.to_csv(os.path.join(DATA_DIR, 'revenue_records.csv'), index=False)
    delays.to_csv(os.path.join(DATA_DIR, 'delay_records.csv'), index=False)
    
    print("Data Generation Complete! All files saved in the 'data' directory.")

if __name__ == "__main__":
    main()
