extends CanvasLayer

const Scenarios = preload("res://debug/test_scenarios.gd")
var game: Node
var previous_pause := false
@onready var menu: PanelContainer = $Menu

func attach(controller: Node) -> void:
	game = controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	var warehouse: OptionButton = $Menu/Stack/Warehouse
	for pair in ["A → B", "A → C", "B → A", "B → C", "C → A", "C → B"]:
		warehouse.add_item("Second arrangement: " + pair)
	$Menu/Stack/Load.pressed.connect(load_scenario)
	$Menu/Stack/Close.pressed.connect(close_menu)
	$Menu/Stack/Chapter.item_selected.connect(_chapter_selected)
	_chapter_selected($Menu/Stack/Chapter.selected)
	if Engine.has_meta("aa4_debug_scenario"):
		var config: Dictionary = Engine.get_meta("aa4_debug_scenario")
		Engine.remove_meta("aa4_debug_scenario")
		Scenarios.apply.call_deferred(game, config)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		get_viewport().set_input_as_handled()
		if menu.visible:
			close_menu()
		else:
			previous_pause = get_tree().paused
			get_tree().paused = true
			menu.show()

func close_menu() -> void:
	menu.hide()
	get_tree().paused = previous_pause

func load_scenario() -> void:
	var priority: OptionButton = $Menu/Stack/Priority
	Engine.set_meta("aa4_debug_scenario", {
		"chapter": $Menu/Stack/Chapter.selected,
		"priority": priority.get_item_text(priority.selected),
		"checkpoint": $Menu/Stack/Checkpoint.selected,
		"warehouse": $Menu/Stack/Warehouse.selected,
		"accepted": int($Menu/Stack/Accepted.value)
	})
	get_tree().paused = false
	get_tree().reload_current_scene()

func _chapter_selected(index: int) -> void:
	$Menu/Stack/Checkpoint.disabled = index != 1
	$Menu/Stack/Warehouse.disabled = index != 2
