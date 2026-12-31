extends Control

const GameState = preload("res://scripts/game_state.gd")
const GRID_SIZE = 5
const MOVE_IDS = ["up", "down", "left", "right", "stay"]
const ACTION_IDS = ["attack", "defend"]
const COMMANDER_IDS = ["none", "recon", "reinforcement", "airstrike"]
const MOVE_NAMES = {
    "up": "Вверх",
    "down": "Вниз",
    "left": "Влево",
    "right": "Вправо",
    "stay": "На месте"
}
const ACTION_NAMES = {
    "attack": "Атаковать",
    "defend": "Защита"
}
const COMMANDER_NAMES = {
    "none": "Без способности",
    "recon": "Разведка (1 ОК)",
    "reinforcement": "Подкрепление (2 ОК)",
    "airstrike": "Авиаудар (2 ОК)"
}
const UNIT_SHORT = {
    "infantry": "П",
    "artillery": "А"
}

var game_state
var player_orders: Dictionary = {}
var enemy_orders: Array = []
var player_unit_ids: Array = []
var enemy_unit_ids: Array = []
var selected_unit_id = ""
var selected_commander = "none"
var selected_target_id = ""
var updating_ui = false
var grid_container: GridContainer
var cell_panels: Array = []
var cell_labels: Array = []
var round_label: Label
var player_hp_label: Label
var enemy_hp_label: Label
var commander_label: Label
var result_label: Label
var intel_label: Label
var pending_label: Label
var unit_option: OptionButton
var move_option: OptionButton
var action_option: OptionButton
var commander_option: OptionButton
var target_option: OptionButton
var use_ability_button: Button
var execute_button: Button
var log_edit: TextEdit
var log_text = ""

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
    layout.add_theme_constant_override("separation", 10)
    margin.add_child(layout)

    var title := Label.new()
    title.text = "Wargame: Godot prototype"
    title.add_theme_font_size_override("font_size", 24)
    layout.add_child(title)

    var description := Label.new()
    description.text = "Назначьте приказы каждому юниту. Командир может использовать одну способность за раунд."
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(description)

    var stats := HBoxContainer.new()
    stats.add_theme_constant_override("separation", 18)
    layout.add_child(stats)
    round_label = Label.new()
    player_hp_label = Label.new()
    enemy_hp_label = Label.new()
    commander_label = Label.new()
    stats.add_child(round_label)
    stats.add_child(player_hp_label)
    stats.add_child(enemy_hp_label)
    stats.add_child(commander_label)

    grid_container = GridContainer.new()
    grid_container.columns = GRID_SIZE
    grid_container.add_theme_constant_override("h_separation", 4)
    grid_container.add_theme_constant_override("v_separation", 4)
    layout.add_child(grid_container)

    for _index in range(GRID_SIZE * GRID_SIZE):
        var panel := PanelContainer.new()
        panel.custom_minimum_size = Vector2(72, 64)
        var label := Label.new()
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        panel.add_child(label)
        grid_container.add_child(panel)
        cell_panels.append(panel)
        cell_labels.append(label)

    var unit_row := HBoxContainer.new()
    unit_row.add_theme_constant_override("separation", 8)
    layout.add_child(unit_row)
    var unit_label := Label.new()
    unit_label.text = "Юнит:"
    unit_row.add_child(unit_label)
    unit_option = OptionButton.new()
    unit_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    unit_option.item_selected.connect(_on_unit_selected)
    unit_row.add_child(unit_option)

    var order_row := HBoxContainer.new()
    order_row.add_theme_constant_override("separation", 8)
    layout.add_child(order_row)
    var move_label := Label.new()
    move_label.text = "Перемещение:"
    order_row.add_child(move_label)
    move_option = OptionButton.new()
    for move_id in MOVE_IDS:
        move_option.add_item(MOVE_NAMES[move_id])
    move_option.item_selected.connect(_on_move_selected)
    order_row.add_child(move_option)
    var action_label := Label.new()
    action_label.text = "Действие:"
    order_row.add_child(action_label)
    action_option = OptionButton.new()
    for action_id in ACTION_IDS:
        action_option.add_item(ACTION_NAMES[action_id])
    action_option.item_selected.connect(_on_action_selected)
    order_row.add_child(action_option)

    var commander_row := HBoxContainer.new()
    commander_row.add_theme_constant_override("separation", 8)
    layout.add_child(commander_row)
    var commander_title := Label.new()
    commander_title.text = "Командир:"
    commander_row.add_child(commander_title)
    commander_option = OptionButton.new()
    commander_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for commander_id in COMMANDER_IDS:
        commander_option.add_item(COMMANDER_NAMES[commander_id])
    commander_option.item_selected.connect(_on_commander_selected)
    commander_row.add_child(commander_option)
    target_option = OptionButton.new()
    target_option.item_selected.connect(_on_target_selected)
    commander_row.add_child(target_option)
    use_ability_button = Button.new()
    use_ability_button.text = "Применить"
    use_ability_button.pressed.connect(_on_use_ability_pressed)
    commander_row.add_child(use_ability_button)

    intel_label = Label.new()
    intel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(intel_label)
    pending_label = Label.new()
    pending_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(pending_label)

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    layout.add_child(buttons)
    execute_button = Button.new()
    execute_button.text = "Выполнить раунд"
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
    log_edit.custom_minimum_size = Vector2(0, 140)
    log_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(log_edit)

func _new_game() -> void:
    game_state = GameState.new()
    player_orders = {}
    enemy_orders = []
    selected_unit_id = ""
    selected_commander = "none"
    selected_target_id = ""
    log_text = ""
    log_edit.text = ""
    updating_ui = true
    commander_option.select(0)
    updating_ui = false
    _sync_player_orders()
    _prepare_enemy_turn()
    _refresh_enemy_targets()
    _render()
    _add_log("Новая игра. Назначьте приказы юнитам и при желании примените способность командира.")

func _sync_player_orders() -> void:
    var state: Dictionary = game_state.get_state()
    var new_orders: Dictionary = {}
    var ids: Array = []
    for unit in state["units"]["player"]:
        var id = str(unit["id"])
        ids.append(id)
        if player_orders.has(id):
            new_orders[id] = player_orders[id]
        else:
            new_orders[id] = {"unit_id": id, "move": "stay", "action": "attack"}
    player_orders = new_orders
    if ids.is_empty():
        selected_unit_id = ""
    elif not ids.has(selected_unit_id):
        selected_unit_id = str(ids[0])
    _refresh_unit_options()

func _refresh_unit_options() -> void:
    updating_ui = true
    unit_option.clear()
    player_unit_ids.clear()
    var state: Dictionary = game_state.get_state()
    var index = 0
    for unit in state["units"]["player"]:
        var id = str(unit["id"])
        player_unit_ids.append(id)
        unit_option.add_item("%s %s (%d HP)" % [unit["name"], id, int(unit["hp"])])
        if id == selected_unit_id:
            unit_option.select(index)
        index += 1
    updating_ui = false
    _update_order_controls()

func _update_order_controls() -> void:
    updating_ui = true
    if player_orders.has(selected_unit_id):
        var order: Dictionary = player_orders[selected_unit_id]
        var move_index = MOVE_IDS.find(str(order["move"]))
        var action_index = ACTION_IDS.find(str(order["action"]))
        if move_index >= 0:
            move_option.select(move_index)
        if action_index >= 0:
            action_option.select(action_index)
    updating_ui = false

func _refresh_enemy_targets() -> void:
    updating_ui = true
    target_option.clear()
    enemy_unit_ids.clear()
    var state: Dictionary = game_state.get_state()
    var index = 0
    for unit in state["units"]["enemy"]:
        var id = str(unit["id"])
        enemy_unit_ids.append(id)
        target_option.add_item("%s %s (%d HP)" % [unit["name"], id, int(unit["hp"])])
        if id == selected_target_id:
            target_option.select(index)
        index += 1
    updating_ui = false
    if enemy_unit_ids.is_empty():
        selected_target_id = ""
    elif not enemy_unit_ids.has(selected_target_id):
        selected_target_id = str(enemy_unit_ids[0])
        target_option.select(0)

func _prepare_enemy_turn() -> void:
    if game_state.get_state()["winner"] != "":
        enemy_orders = []
        return
    enemy_orders = game_state.choose_ai_orders()
    var action: Dictionary = game_state.choose_ai_commander_ability()
    if not action.is_empty():
        var ability = str(action["ability"])
        var target_id = str(action.get("target_id", ""))
        game_state.use_commander_ability("enemy", ability, target_id)

func _render() -> void:
    var state: Dictionary = game_state.get_state()
    round_label.text = "Раунд: %d" % int(state["round"])
    player_hp_label.text = "Ваши войска: %d, HP %d" % [state["units"]["player"].size(), _total_hp(state["units"]["player"])]
    enemy_hp_label.text = "Враги: %d, HP %d" % [state["units"]["enemy"].size(), _total_hp(state["units"]["enemy"])]
    commander_label.text = "ОК: вы %d, ИИ %d" % [int(state["command_points"]["player"]), int(state["command_points"]["enemy"])]
    execute_button.disabled = state["winner"] != ""
    use_ability_button.disabled = selected_commander == "none" or bool(state["commander_used"]["player"]) or state["winner"] != ""
    commander_option.disabled = bool(state["commander_used"]["player"]) or state["winner"] != ""
    target_option.disabled = selected_commander != "airstrike" or state["winner"] != ""
    move_option.disabled = selected_unit_id == "" or state["winner"] != ""
    action_option.disabled = selected_unit_id == "" or state["winner"] != ""

    if state["winner"] == "player":
        result_label.text = "Победа!"
    elif state["winner"] == "enemy":
        result_label.text = "Поражение."
    elif state["winner"] == "draw":
        result_label.text = "Ничья."
    else:
        result_label.text = ""

    if bool(state["recon"]["player"]):
        intel_label.text = "Разведка: " + _format_orders(enemy_orders)
    else:
        intel_label.text = "Приказы противника скрыты."

    var pending_text = ""
    for ability in state["pending_abilities"]:
        if str(ability["side"]) == "player":
            if pending_text != "":
                pending_text += "; "
            pending_text += "%s (раунд %d)" % [COMMANDER_NAMES[ability["ability"]], int(ability["execute_round"])]
    if pending_text == "":
        pending_label.text = "Отложенные способности: нет"
    else:
        pending_label.text = "Отложенные способности: " + pending_text
    _render_grid(state)

func _render_grid(state: Dictionary) -> void:
    for y in range(GRID_SIZE):
        for x in range(GRID_SIZE):
            var index = y * GRID_SIZE + x
            var label: Label = cell_labels[index]
            label.text = ""
            var player_here = false
            var enemy_here = false
            for unit in state["units"]["player"]:
                if int(unit["x"]) == x and int(unit["y"]) == y:
                    player_here = true
                    if label.text != "":
                        label.text += " "
                    label.text += _unit_marker(unit, "player")
            for unit in state["units"]["enemy"]:
                if int(unit["x"]) == x and int(unit["y"]) == y:
                    enemy_here = true
                    if label.text != "":
                        label.text += " "
                    label.text += _unit_marker(unit, "enemy")
            var color = Color(0.106, 0.141, 0.188)
            if player_here:
                color = Color(0.09, 0.30, 0.23)
            if enemy_here:
                color = Color(0.35, 0.14, 0.19)
            label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
            _style_cell(cell_panels[index], color)

func _unit_marker(unit: Dictionary, side: String) -> String:
    var side_short = "В" if side == "player" else "И"
    return "%s%s%d" % [side_short, UNIT_SHORT[unit["type"]], int(unit["hp"])]

func _total_hp(units: Array) -> int:
    var total = 0
    for unit in units:
        total += int(unit["hp"])
    return total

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

func _on_unit_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= player_unit_ids.size():
        return
    selected_unit_id = str(player_unit_ids[index])
    _update_order_controls()

func _on_move_selected(index: int) -> void:
    if updating_ui or selected_unit_id == "" or not player_orders.has(selected_unit_id):
        return
    var order: Dictionary = player_orders[selected_unit_id]
    order["move"] = MOVE_IDS[index]
    player_orders[selected_unit_id] = order

func _on_action_selected(index: int) -> void:
    if updating_ui or selected_unit_id == "" or not player_orders.has(selected_unit_id):
        return
    var order: Dictionary = player_orders[selected_unit_id]
    order["action"] = ACTION_IDS[index]
    player_orders[selected_unit_id] = order

func _on_commander_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= COMMANDER_IDS.size():
        return
    selected_commander = COMMANDER_IDS[index]
    _render()

func _on_target_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= enemy_unit_ids.size():
        return
    selected_target_id = str(enemy_unit_ids[index])

func _on_use_ability_pressed() -> void:
    if selected_commander == "none":
        return
    var result: Dictionary = game_state.use_commander_ability("player", selected_commander, selected_target_id)
    if str(result.get("type", "")) == "error":
        _add_log(str(result.get("message", "Не удалось применить способность")))
    else:
        if selected_commander == "recon":
            _add_log("Разведка активна: приказы противника открыты на этот раунд.")
        elif selected_commander == "reinforcement":
            _add_log("Подкрепление вызвано и прибудет в следующем раунде.")
        elif selected_commander == "airstrike":
            _add_log("Авиаудар по %s назначен на следующий раунд." % _unit_name(selected_target_id))
        selected_commander = "none"
        updating_ui = true
        commander_option.select(0)
        updating_ui = false
    _render()

func _on_execute_pressed() -> void:
    var state: Dictionary = game_state.get_state()
    if state["winner"] != "":
        return
    var orders: Array = []
    for unit in state["units"]["player"]:
        var id = str(unit["id"])
        var order: Dictionary = player_orders.get(id, {"move": "stay", "action": "attack"})
        orders.append({"unit_id": id, "move": order["move"], "action": order["action"]})
    var previous_round = int(state["round"])
    var previous_enemy_orders: Array = enemy_orders.duplicate(true)
    var events: Array = game_state.execute_round(orders, enemy_orders)
    if events.is_empty():
        _add_log("Не удалось выполнить раунд.")
        return
    _add_log("Раунд %d. Ваши приказы: %s" % [previous_round, _format_orders(orders)])
    _add_log("Приказы противника: %s" % _format_orders(previous_enemy_orders))
    for event in events:
        _log_event(event)
    _sync_player_orders()
    if game_state.get_state()["winner"] == "":
        _prepare_enemy_turn()
    else:
        enemy_orders = []
    _refresh_enemy_targets()
    _render()

func _log_event(event: Dictionary) -> void:
    if event["type"] == "movement":
        if bool(event["collision"]):
            _add_log("Столкновение: часть юнитов осталась на местах.")
        else:
            _add_log("Перемещение выполнено одновременно.")
    elif event["type"] == "combat":
        var attacks: Array = event["attacks"]
        if attacks.is_empty():
            _add_log("В фазе боя атак не было.")
        for attack in attacks:
            _add_log("%s атакует %s: урон %d." % [
                _unit_name(str(attack["attacker_id"])),
                _unit_name(str(attack["target_id"])),
                int(attack["damage"])
            ])
    elif event["type"] == "ability":
        if not bool(event["success"]):
            _add_log("Отложенная способность не сработала: цель недоступна.")
        elif str(event["ability"]) == "reinforcement":
            _add_log("Подкрепление прибыло: %s." % _unit_name(str(event["unit_id"])))
        elif str(event["ability"]) == "airstrike":
            _add_log("Авиаудар по %s: урон %d." % [
                _unit_name(str(event["target_id"])),
                int(event["damage"])
            ])

func _format_orders(orders: Array) -> String:
    if orders.is_empty():
        return "нет"
    var text = ""
    for order in orders:
        if text != "":
            text += "; "
        var id = str(order.get("unit_id", ""))
        var move = str(order.get("move", "stay"))
        var action = str(order.get("action", "defend"))
        text += "%s: %s, %s" % [
            _unit_name(id),
            MOVE_NAMES.get(move, move),
            ACTION_NAMES.get(action, action)
        ]
    return text

func _unit_name(id: String) -> String:
    var state: Dictionary = game_state.get_state()
    for side in ["player", "enemy"]:
        for unit in state["units"][side]:
            if str(unit["id"]) == id:
                return str(unit["name"])
    return id

func _add_log(message: String) -> void:
    if log_text != "":
        log_text += "\n"
    log_text += message
    log_edit.text = log_text
