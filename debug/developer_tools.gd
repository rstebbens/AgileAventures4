extends CanvasLayer

const Scenarios = preload("res://debug/test_scenarios.gd")
var game: Node
var previous_pause := false
@onready var menu: PanelContainer = $Menu

func attach(controller: Node) -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	game = controller
	$Menu/Stack/Inspect.pressed.connect(open_inspector)
	$Inspector/Stack/Close.pressed.connect(close_menu)
	get_viewport().size_changed.connect(_resize_inspector)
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
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode not in [KEY_F5, KEY_F6] and not (event.keycode == KEY_ESCAPE and $Inspector.visible):
		return
	get_viewport().set_input_as_handled()
	if $Inspector.visible:
		close_menu()
	elif event.keycode == KEY_F6:
		open_inspector()
	elif menu.visible:
		close_menu()
	else:
		previous_pause = get_tree().paused
		get_tree().paused = true
		menu.show()

func open_inspector() -> void:
	if not OS.is_debug_build() or $Inspector.visible:
		return
	if not menu.visible:
		previous_pause = get_tree().paused
		get_tree().paused = true
	menu.hide()
	$Inspector.show()
	_resize_inspector()
	$Inspector/Stack/Report.text = preload("res://debug/state_inspector.gd").describe(game)
	$Inspector/Stack/Report.scroll_to_line(0)

func close_menu() -> void:
	$Inspector.hide()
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

func _resize_inspector() -> void:
	if not $Inspector.visible:
		return
	var width := get_viewport().get_visible_rect().size.x
	var pixels := maxf(1.0, float(get_window().size.x))
	var font_size := clampi(ceili(16.0 * width / pixels), 16, 48)
	$Inspector/Stack/Report.add_theme_font_size_override("normal_font_size", font_size)
	$Inspector/Stack/Close.add_theme_font_size_override("font_size", font_size)
