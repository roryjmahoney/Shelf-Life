class_name TutorialSystem
extends RefCounted

## Non-blocking 5-step interactive onboarding that lets players play immediately
## and retires cleanly once the core retail loop is mastered.

func evaluate(state: StoreState) -> void:
	if state.tutorial_step >= 5:
		return
	match state.tutorial_step:
		0:
			if state.restock_actions >= 1:
				state.tutorial_step = 1
		1:
			if state.total_customers_served >= 1:
				state.tutorial_step = 2
		2:
			if not state.pending_deliveries.is_empty() or state.get_total_backroom_units() >= 140:
				state.tutorial_step = 3
		3:
			if state.employees.size() >= 1:
				state.tutorial_step = 4
		4:
			if state.expansions_completed >= 1 or state.owned_parcels.size() >= 2:
				state.tutorial_step = 5

func get_prompt(state: StoreState) -> String:
	match state.tutorial_step:
		0: return "Tap a shelf to top up its merchandise"
		1: return "Tap the register when a shopper arrives"
		2: return "Open Stock to order wholesale goods"
		3: return "Hire a Cashier or Stocker in Staff"
		4: return "Expand your shop floor in Build"
		_: return ""
