extends Resource
## Shared gameplay settings. Edit default_game_rules.tres in Godot's Inspector.
## Department JSON files continue to own their authored decision effects.

@export_group("Production and delivery")
@export var base_daily_capacity := 3.0
@export var delivery_days := 113
@export var default_order_target := 1200
# Used before a decision and for legacy saves whose QA sample had no accepted bikes.
@export_range(0.01, 1.0, 0.01) var fallback_pass_rate := 0.55

@export_group("Inventory")
@export var inventory_capacity := 6

@export_group("Recruitment")
@export var initial_hire_limit := 1
@export var skilled_arrival_days := 30
@export var unskilled_arrival_days := 10
@export var novice_ramp_days := 14
@export_range(0.0, 1.0, 0.01) var novice_initial_productivity := 0.25
@export_range(0.0, 1.0, 0.01) var novice_initial_quality := 0.75

@export_group("Warehouse")
@export var warehouse_commitment_limit := 2
@export var initial_warehouse_wait_minutes := 30
@export var warehouse_wait_minutes := {"A": 20, "B": 10, "C": 25}

@export_group("Finance and returns")
@export var commission_capacity := {"orders": 1.0, "delivery": 1.05, "shared": 1.10}
@export var returns_capacity_multiplier := 0.75

@export_group("Safety reporting")
@export var historical_incidents := 7
