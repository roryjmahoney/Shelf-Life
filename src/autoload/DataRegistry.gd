extends Node

## Loads and indexes all data-driven JSON catalogs from res://data/.

var departments: Dictionary = {} # id -> Dictionary
var departments_list: Array[Dictionary] = []
var products: Dictionary = {} # id -> Dictionary
var products_list: Array[Dictionary] = []
var products_by_dept: Dictionary = {} # dept_id -> Array[Dictionary]
var fixtures: Dictionary = {} # id -> Dictionary
var fixtures_list: Array[Dictionary] = []
var roles: Dictionary = {} # id -> Dictionary
var roles_list: Array[Dictionary] = []
var construction: Dictionary = {}
var events_list: Array = []
var stages_list: Array = []
var achievements_list: Array = []
var achievements: Dictionary = {} # id -> Dictionary
var leaderboards_list: Array = []

var _loaded: bool = false

func _ready() -> void:
	ensure_loaded()

func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true

	var dept_json: Dictionary = _load_json("res://data/departments.json")
	for item: Variant in dept_json.get("departments", []):
		var d: Dictionary = item as Dictionary
		var id: String = str(d.get("id", ""))
		departments[id] = d
		departments_list.append(d)
		products_by_dept[id] = []

	var prod_json: Dictionary = _load_json("res://data/products.json")
	for item: Variant in prod_json.get("products", []):
		var p: Dictionary = item as Dictionary
		var id: String = str(p.get("id", ""))
		var dept_id: String = str(p.get("dept", ""))
		products[id] = p
		products_list.append(p)
		if products_by_dept.has(dept_id):
			(products_by_dept[dept_id] as Array).append(p)

	var fix_json: Dictionary = _load_json("res://data/fixtures.json")
	for item: Variant in fix_json.get("fixtures", []):
		var f: Dictionary = item as Dictionary
		var id: String = str(f.get("id", ""))
		fixtures[id] = f
		fixtures_list.append(f)

	var emp_json: Dictionary = _load_json("res://data/employees.json")
	for item: Variant in emp_json.get("roles", []):
		var r: Dictionary = item as Dictionary
		var id: String = str(r.get("id", ""))
		roles[id] = r
		roles_list.append(r)

	construction = _load_json("res://data/construction.json")
	var ev_json: Dictionary = _load_json("res://data/events.json")
	events_list = ev_json.get("events", [])
	var st_json: Dictionary = _load_json("res://data/milestones.json")
	stages_list = st_json.get("stages", [])
	var ach_json: Dictionary = _load_json("res://data/achievements.json")
	achievements_list = ach_json.get("achievements", [])
	leaderboards_list = ach_json.get("leaderboards", [])
	for item: Variant in achievements_list:
		var a: Dictionary = item as Dictionary
		achievements[str(a.get("id", ""))] = a

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry missing JSON: " + path)
		return {}
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("DataRegistry failed parsing JSON: " + path)
	return {}
