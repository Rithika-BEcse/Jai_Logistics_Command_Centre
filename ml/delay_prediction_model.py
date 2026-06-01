import pandas as pd
import numpy as np
import os
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler, OneHotEncoder
from sklearn.compose import ColumnTransformer
from sklearn.pipeline import Pipeline
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report, confusion_matrix, roc_auc_score
# Note: XGBoost is optional but recommended if installed.
try:
    from xgboost import XGBClassifier
    HAS_XGB = True
except ImportError:
    HAS_XGB = False

# ==========================================
# 1. Data Preparation & Feature Engineering
# ==========================================
print("Loading and Preparing Data...")
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE_DIR, 'data')

try:
    shipments = pd.read_csv(os.path.join(DATA_DIR, 'shipments.csv'))
    vehicles = pd.read_csv(os.path.join(DATA_DIR, 'vehicles.csv'))
    routes = pd.read_csv(os.path.join(DATA_DIR, 'routes.csv'))
    drivers = pd.read_csv(os.path.join(DATA_DIR, 'drivers.csv'))
    customers = pd.read_csv(os.path.join(DATA_DIR, 'customers.csv'))
except FileNotFoundError:
    print("WARNING: CSV files not found. Please run the generation script first.")
    exit()

# Merge into Analytical Base Table (ABT)
df = shipments.merge(vehicles[['vehicle_id', 'vehicle_type', 'capacity_kg', 'purchase_year']], on='vehicle_id', how='left')
df = df.merge(routes[['route_id', 'distance_km', 'destination_city']], on='route_id', how='left')
df = df.merge(drivers[['driver_id', 'experience_years', 'performance_rating']], on='driver_id', how='left')
df = df.merge(customers[['customer_id', 'customer_tier']], on='customer_id', how='left')

# Feature Engineering
df['dispatch_date'] = pd.to_datetime(df['dispatch_date'])
df['dispatch_month'] = df['dispatch_date'].dt.month
df['is_monsoon'] = df['dispatch_month'].isin([7, 8, 9]).astype(int)
df['payload_ratio'] = df['shipment_weight_kg'] / df['capacity_kg']
df['vehicle_age'] = 2024 - df['purchase_year']

# Target Variable
df['target_is_delayed'] = (df['shipment_status'] == 'Delayed').astype(int)

# 🛑 CRITICAL: Prevent Data Leakage
# We MUST drop post-dispatch columns that the model wouldn't know at the time of prediction.
drop_cols = [
    'shipment_id', 'customer_id', 'route_id', 'vehicle_id', 'driver_id',
    'booking_date', 'dispatch_date', 'expected_delivery_date', 'actual_delivery_date',
    'shipment_status', 'shipment_value_inr'
]
df_clean = df.drop(columns=drop_cols)

# Define Features
X = df_clean.drop(columns=['target_is_delayed'])
y = df_clean['target_is_delayed']

categorical_features = ['vehicle_type', 'destination_city', 'customer_tier']
numeric_features = ['shipment_weight_kg', 'capacity_kg', 'distance_km', 'experience_years', 
                    'performance_rating', 'dispatch_month', 'is_monsoon', 'payload_ratio', 'vehicle_age']

# ==========================================
# 2. Pipeline Creation & Train/Test Split
# ==========================================
print("Splitting Data 80/20...")
X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42, stratify=y)

preprocessor = ColumnTransformer(
    transformers=[
        ('num', StandardScaler(), numeric_features),
        ('cat', OneHotEncoder(handle_unknown='ignore', drop='first'), categorical_features)
    ])

# Initialize Models to Compare
models = {
    'Logistic Regression': LogisticRegression(max_iter=1000, class_weight='balanced', random_state=42),
    'Random Forest': RandomForestClassifier(n_estimators=100, max_depth=10, class_weight='balanced', random_state=42)
}
if HAS_XGB:
    models['XGBoost'] = XGBClassifier(n_estimators=100, max_depth=6, learning_rate=0.1, scale_pos_weight=4, random_state=42)

# ==========================================
# 3. Model Training & Evaluation
# ==========================================
best_roc_auc = 0
best_model_name = ""
best_pipeline = None

for name, model in models.items():
    print(f"\n--- Training {name} ---")
    pipeline = Pipeline(steps=[('preprocessor', preprocessor), ('classifier', model)])
    pipeline.fit(X_train, y_train)
    
    y_pred = pipeline.predict(X_test)
    y_proba = pipeline.predict_proba(X_test)[:, 1]
    
    roc_auc = roc_auc_score(y_test, y_proba)
    print(f"ROC-AUC Score: {roc_auc:.4f}")
    print("Confusion Matrix:\n", confusion_matrix(y_test, y_pred))
    print("Classification Report:\n", classification_report(y_test, y_pred))
    
    if roc_auc > best_roc_auc:
        best_roc_auc = roc_auc
        best_model_name = name
        best_pipeline = pipeline

print(f"\nBest Model: {best_model_name} (ROC-AUC: {best_roc_auc:.4f})")

# ==========================================
# 4. Feature Importance Analysis
# ==========================================
if best_model_name in ['Random Forest', 'XGBoost']:
    print("\n--- Feature Importance ---")
    model_obj = best_pipeline.named_steps['classifier']
    feature_names = numeric_features + list(best_pipeline.named_steps['preprocessor'].named_transformers_['cat'].get_feature_names_out(categorical_features))
    
    importances = model_obj.feature_importances_
    feature_importance_df = pd.DataFrame({'Feature': feature_names, 'Importance': importances})
    feature_importance_df = feature_importance_df.sort_values(by='Importance', ascending=False)
    
    print(feature_importance_df.head(10))

# ==========================================
# 5. Risk Scoring Framework Implementation
# ==========================================
print("\n--- Generating Risk Scoring Framework ---")
# Apply the best model to generate probabilities for the entire dataset
full_proba = best_pipeline.predict_proba(X)[:, 1]
df['ml_risk_probability'] = full_proba

# Define Risk Tiers based on probability thresholds
def assign_risk_tier(prob):
    if prob < 0.30:
        return 'Low Risk'
    elif prob < 0.70:
        return 'Medium Risk'
    else:
        return 'High Risk'

df['risk_tier'] = df['ml_risk_probability'].apply(assign_risk_tier)

risk_distribution = df['risk_tier'].value_counts(normalize=True) * 100
print("Overall Risk Distribution:")
print(risk_distribution.round(2).astype(str) + '%')

print("\nDeploy Recommendation:")
print("In a real Jai Logistics environment, any shipment flagged as 'High Risk' should instantly trigger an automated alert to the Hub Manager. They can then manually swap the driver (to someone with higher experience) or upgrade the vehicle type to mitigate the SLA breach BEFORE dispatch.")
