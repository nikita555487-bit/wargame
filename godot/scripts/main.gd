extends Control

const GameState = preload("res://scripts/game_state.gd")
const GRID_SIZE := 5
const MOVE_IDS := ["up", "down", "left", "right", "stay"]
const ACTION_IDS := ["attack", "defend"]
const MOVE_NAMES := {
    "up": "Вверх",
    "down": "Вниз",
    "left": "Влево",
    "right": "Вправо",
    "stay": "На месте"
}
const ACTION_NAMES := {
    "attack": "Атаковать",
    "defend": "Защита"
}

var game_state
var enemy_order: Dictionary = {}
var selected_move := "stay"
var selected_action := "attack"
var grid_container: GridContainer
var cell_panels: Array = []
var cell_labels: Array = []
var round_label: Label
var player_hp_label: Label
var enemy_hp_label: Label
var result_label: Label
var move_option: OptionButton
var action_option: OptionButton
var execute_button: Button
var log_edit: TextEdit
var log_text := ""

func _ready() -> void:
    _build_ui()
    _new_game()

func _build_ui() -> void:
    var margin := MarginContainer.new()
    add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 20)
    margin.add_theme_constant_override("margin_top", 20)
    margin.add_theme_constant_override("margin_right", 20)
    margin.add_theme_constant_override("margin_bottom", 20)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 12)
    margin.add_child(layout)

    var title := Label.new()
    title.text = "Wargame: Godot prototype"
    title.add_theme_font_size_override("font_size", 24)
    layout.add_child(title)

    var description := Label.new()
    description.text = "Выберите скрытые приказы. Приказ противника откроется после выполнения раунда."
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(description)

    var stats := HBoxContainer.new()
    stats.add_theme_constant_override("separation", 24)
    layout.add_child(stats)
    round_label = Label.new()
    player_hp_label = Label.new()
    enemy_hp_label = Label.new()
    stats.add_child(round_label)
    stats.add_child(player_hp_label)
    stats.add_child(enemy_hp_label)

    grid_container = GridContainer.new()
    grid_container.columns = GRID_SIZE
    grid_container.add_theme_constant_override("h_separation", 4)
    grid_container.add_theme_constant_override("v_separation", 4)
    layout.add_child(grid_container)

    for index in range(GRID_SIZE * GRID_SIZE):
        var panel := PanelContainer.new()
        panel.custom_minimum_size = Vector2(64, 64)
        var label := Label.new()
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        panel.add_child(label)
        grid_container.add_child(panel)
        cell_panels.append(panel)
        cell_labels.append(label)

    var controls := HBoxContainer.new()
    controls.add_theme_constant_override("separation", 12)
    layout.add_child(controls)
    var move_label := Label.new()
    move_label.text = "Перемещение:"
    controls.add_child(move_label)
    move_option = OptionButton.new()
    for move_id in MOVE_IDS:
        move_option.add_item(MOVE_NAMES[move_id])
    move_option.item_selected.connect(_on_move_selected)
    controls.add_child(move_option)

    var action_label := Label.new()
    action_label.text = "Действие:"
    controls.add_child(action_label)
    action_option = OptionButton.new()
    for action_id in ACTION_IDS:
        action_option.add_item(ACTION_NAMES[action_id])
    action_option.item_selected.connect(_on_action_selected)
    controls.add_child(action_option)

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    layout.add_child(buttons)
    execute_button = Button.new()
    execute_button.text = "Открыть приказы и выполнить ход"
    execute_button.pressed.connect(_on_execute_pressed)
    buttons.add_child(execute_button)
    var new_game_button := Button.new()
    new_game_button.text = "Новая игра"
    new_game_button.pressed.connect(_new_game)
    buttons.add_child(new_game_button)

    result_label = Label.new()
    layout.add_child(result_label)

    log_edit = TextEdit.new()
    log_edit.editable = false
    log_edit.custom_minimum_size = Vector2(0, 180)
    log_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(log_edit)

func _new_game() -> void:
    game_state = GameState.new()
    enemy_order = game_state.choose_ai_order()
    selected_move = "stay"
    selected_action = "attack"
    move_option.select(MOVE_IDS.find("stay"))
    action_option.select(0)
    log_text = ""
    log_edit.text = ""
    _add_log("Новая игра. Выберите скрытые приказы.")
    _render()

func _render() -> void:
    var state: Dictionary = game_state.get_state()
    round_label.text = "Раунд: %d" % int(state["round"])
    player_hp_label.text = "Ваши HP: %d" % int(state["player"]["hp"])
    enemy_hp_label.text = "HP противника: %d" % int(state["enemy"]["hp"])
    execute_button.disabled = state["winner"] != ""

    if state["winner"] == "player":
        result_label.text = "Победа!"
    elif state["winner"] == "enemy":
        result_label.text = "Поражение."
    elif state["winner"] == "draw":
        result_label.text = "Ничья."
    else:
        result_label.text = ""

    var player: Dictionary = state["player"]
    var enemy: Dictionary = state["enemy"]
    for y in range(GRID_SIZE):
        for x in range(GRID_SIZE):
            var index := y * GRID_SIZE + x
            var player_here := int(player["x"]) == x and int(player["y"]) == y
            var enemy_here := int(enemy["x"]) == x and int(enemy["y"]) == y
            var label: Label = cell_labels[index]
            label.text = ""
            var color := Color(0.106, 0.141, 0.188)
            if player_here:
                label.text = "Вы"
                color = Color(0.09, 0.30, 0.23)
            if enemy_here:
                label.text = "ИИ" if label.text == "" else label.text + " + ИИ"
                color = Color(0.35, 0.14, 0.19)
            label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
            _style_cell(cell_panels[index], color)

func _style_cell(panel: PanelContainer, color: Color) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = Color(0.20, 0.25, 0.33)
    style.border_width_left = 1
    style.border_width_top = 1
    style.border_width_right = 1
    style.border_width_bottom = 1
    style.corner_radius_top_left = 4
    style.corner_radius_top_right = 4
    style.corner_radius_bottom_left = 4
    style.corner_radius_bottom_right = 4
    panel.add_theme_stylebox_override("panel", style)

func _on_move_selected(index: int) -> void:
    selected_move = MOVE_IDS[index]

func _on_action_selected(index: int) -> void:
    selected_action = ACTION_IDS[index]

func _on_execute_pressed() -> void:
    var state: Dictionary = game_state.get_state()
    if state["winner"] != "":
        return
    var previous_round := int(state["round"])
    var player_order := {"move": selected_move, "action": selected_action}
    var previous_enemy_order: Dictionary = enemy_order.duplicate()
    var events: Array = game_state.execute_round(player_order, enemy_order)

    _add_log("Раунд %d. Вы: %s, %s. Противник: %s, %s." % [
        previous_round,
        MOVE_NAMES[player_order["move"]],
        ACTION_NAMES[player_order["action"]],
        MOVE_NAMES[previous_enemy_order["move"]],
        ACTION_NAMES[previous_enemy_order["action"]]
    ])

    for event in events:
        if event["type"] == "movement":
            if event["collision"]:
                _add_log("Столкновение: оба юнита остались на местах.")
            else:
                _add_log("Перемещение выполнено одновременно.")
        elif event["type"] == "combat":
            _add_log("Дистанция: %d. Урон: вам %d, противнику %d." % [
                int(event["distance"]),
                int(event["damage"]["player"]),
                int(event["damage"]["enemy"])
            ])

    var next_state: Dictionary = game_state.get_state()
    if next_state["winner"] == "":
        enemy_order = game_state.choose_ai_order()
    _render()

func _add_log(message: String) -> void:
    if log_text != "":
        log_text += "\n"
    log_text += message
    log_edit.text = log_text
