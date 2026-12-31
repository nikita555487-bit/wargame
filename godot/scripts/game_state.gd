extends RefCounted

const GRID_SIZE = 5
const VALID_MOVES = ["up", "down", "left", "right", "stay"]
const VALID_ACTIONS = ["attack", "defend"]
const VALID_ABILITIES = ["recon", "reinforcement", "airstrike"]
const ABILITY_COSTS = {"recon": 1, "reinforcement": 2, "airstrike": 2}
const UNIT_TYPES = {
    "infantry": {"name": "Пехота", "short": "П", "hp": 4, "damage": 1, "range": 1},
    "artillery": {"name": "Артиллерия", "short": "А", "hp": 3, "damage": 2, "range": 2}
}

var state: Dictionary

func _init() -> void:
    new_game()

func get_state() -> Dictionary:
    return state

func new_game() -> void:
    state = {
        "round": 1,
        "winner": "",
        "units": {
            "player": [
                _make_unit("p_infantry", "infantry", 0, 1),
                _make_unit("p_artillery", "artillery", 0, 3)
            ],
            "enemy": [
                _make_unit("e_infantry", "infantry", 4, 1),
                _make_unit("e_artillery", "artillery", 4, 3)
            ]
        },
        "command_points": {"player": 3, "enemy": 3},
        "commander_used": {"player": false, "enemy": false},
        "recon": {"player": false, "enemy": false},
        "pending_abilities": [],
        "next_unit_id": 1
    }

func _make_unit(id: String, unit_type: String, x: int, y: int) -> Dictionary:
    var template: Dictionary = UNIT_TYPES[unit_type]
    return {
        "id": id,
        "type": unit_type,
        "name": template["name"],
        "x": x,
        "y": y,
        "hp": int(template["hp"]),
        "max_hp": int(template["hp"]),
        "damage": int(template["damage"]),
        "range": int(template["range"])
    }

func get_unit_by_id(units: Array, id: String) -> Dictionary:
    for unit in units:
        if str(unit["id"]) == id and int(unit["hp"]) > 0:
            return unit
    return {}

func use_commander_ability(side: String, ability: String, target_id: String = "") -> Dictionary:
    if state["winner"] != "":
        return _ability_error("Бой уже завершён")
    if not state["units"].has(side):
        return _ability_error("Неизвестная сторона")
    if not VALID_ABILITIES.has(ability):
        return _ability_error("Неизвестная способность")
    if bool(state["commander_used"][side]):
        return _ability_error("Командир уже действовал в этом раунде")
    var cost = int(ABILITY_COSTS[ability])
    if int(state["command_points"][side]) < cost:
        return _ability_error("Недостаточно командных очков")
    if ability == "airstrike":
        var opponent = "enemy" if side == "player" else "player"
        var target = get_unit_by_id(state["units"][opponent], target_id)
        if target.is_empty():
            return _ability_error("Цель авиаудара не найдена")
    state["command_points"][side] = int(state["command_points"][side]) - cost
    state["commander_used"][side] = true
    if ability == "recon":
        state["recon"][side] = true
    else:
        var pending = {
            "side": side,
            "ability": ability,
            "execute_round": int(state["round"]) + 1
        }
        if ability == "airstrike":
            pending["target_id"] = target_id
        state["pending_abilities"].append(pending)
    return {
        "type": "commander",
        "side": side,
        "ability": ability,
        "delayed": ability != "recon"
    }

func _ability_error(message: String) -> Dictionary:
    return {"type": "error", "message": message}

func choose_ai_orders() -> Array:
    var orders: Array = []
    for unit in state["units"]["enemy"]:
        if int(unit["hp"]) <= 0:
            continue
        var order = {"unit_id": str(unit["id"]), "move": "stay", "action": "attack"}
        var target = _nearest_unit(state["units"]["player"], unit)
        if not target.is_empty() and manhattan(unit, target) > int(unit["range"]):
            order["move"] = _step_toward(unit, target)
        orders.append(order)
    return orders

func choose_ai_commander_ability() -> Dictionary:
    if state["winner"] != "" or bool(state["commander_used"]["enemy"]):
        return {}
    var round_number = int(state["round"])
    var command_points = int(state["command_points"]["enemy"])
    if round_number == 1 and command_points >= 2:
        return {"ability": "reinforcement"}
    if round_number == 2 and command_points >= 2 and not state["units"]["enemy"].is_empty():
        var origin: Dictionary = state["units"]["enemy"][0]
        var target = _nearest_unit(state["units"]["player"], origin)
        if not target.is_empty():
            return {"ability": "airstrike", "target_id": target["id"]}
    return {}

func execute_round(player_orders: Array, enemy_orders: Array) -> Array:
    var events: Array = []
    if state["winner"] != "":
        return events
    if not _valid_orders(player_orders, state["units"]["player"]) or not _valid_orders(enemy_orders, state["units"]["enemy"]):
        push_error("Invalid unit order")
        return events
    var next_state: Dictionary = state.duplicate(true)
    _process_due_abilities(next_state, events)
    _remove_dead_units(next_state)
    _update_winner(next_state)
    if next_state["winner"] != "":
        state = next_state
        return events
    _move_units(next_state, player_orders, enemy_orders, events)
    _combat(next_state, player_orders, enemy_orders, events)
    _remove_dead_units(next_state)
    _update_winner(next_state)
    if next_state["winner"] == "":
        next_state["round"] = int(next_state["round"]) + 1
        next_state["command_points"] = {"player": 3, "enemy": 3}
        next_state["commander_used"] = {"player": false, "enemy": false}
        next_state["recon"] = {"player": false, "enemy": false}
    state = next_state
    return events

func _valid_orders(orders: Array, units: Array) -> bool:
    var ids: Array = []
    for unit in units:
        ids.append(str(unit["id"]))
    for order in orders:
        if not order.has("unit_id"):
            return false
        if not ids.has(str(order["unit_id"])):
            return false
        if not VALID_MOVES.has(str(order.get("move", ""))):
            return false
        if not VALID_ACTIONS.has(str(order.get("action", ""))):
            return false
    return true

func _orders_by_unit(orders: Array) -> Dictionary:
    var result = {}
    for order in orders:
        if order.has("unit_id"):
            result[str(order["unit_id"])] = order
    return result

func _order_for_unit(unit: Dictionary, orders_by_id: Dictionary) -> Dictionary:
    var id = str(unit["id"])
    if orders_by_id.has(id):
        return orders_by_id[id]
    return {"unit_id": id, "move": "stay", "action": "defend"}

func _process_due_abilities(current_state: Dictionary, events: Array) -> void:
    var remaining: Array = []
    for ability in current_state["pending_abilities"]:
        if int(ability["execute_round"]) <= int(current_state["round"]):
            _resolve_ability(current_state, ability, events)
        else:
            remaining.append(ability)
    current_state["pending_abilities"] = remaining

func _resolve_ability(current_state: Dictionary, ability: Dictionary, events: Array) -> void:
    var side = str(ability["side"])
    var ability_type = str(ability["ability"])
    if ability_type == "reinforcement":
        var unit = _spawn_unit(current_state, side)
        if unit.is_empty():
            events.append({"type": "ability", "side": side, "ability": ability_type, "success": false})
        else:
            events.append({"type": "ability", "side": side, "ability": ability_type, "success": true, "unit_id": unit["id"]})
    elif ability_type == "airstrike":
        var opponent = "enemy" if side == "player" else "player"
        var target = get_unit_by_id(current_state["units"][opponent], str(ability.get("target_id", "")))
        if target.is_empty():
            events.append({"type": "ability", "side": side, "ability": ability_type, "success": false})
        else:
            var new_hp = int(target["hp"]) - 2
            target["hp"] = new_hp if new_hp > 0 else 0
            events.append({
                "type": "ability",
                "side": side,
                "ability": ability_type,
                "success": true,
                "target_id": target["id"],
                "damage": 2
            })

func _spawn_unit(current_state: Dictionary, side: String) -> Dictionary:
    var candidates: Array = []
    if side == "player":
        candidates = [Vector2i(0, 0), Vector2i(0, 4), Vector2i(1, 0), Vector2i(1, 4)]
    else:
        candidates = [Vector2i(4, 0), Vector2i(4, 4), Vector2i(3, 0), Vector2i(3, 4)]
    for cell in candidates:
        var cell_position: Vector2i = cell
        if not _is_cell_occupied(current_state, cell_position):
            var id = "%s_reinforcement_%d" % [side, int(current_state["next_unit_id"])]
            current_state["next_unit_id"] = int(current_state["next_unit_id"]) + 1
            var unit = _make_unit(id, "infantry", cell_position.x, cell_position.y)
            current_state["units"][side].append(unit)
            return unit
    return {}

func _is_cell_occupied(current_state: Dictionary, cell: Vector2i) -> bool:
    for side in ["player", "enemy"]:
        for unit in current_state["units"][side]:
            if int(unit["hp"]) > 0 and position_of(unit) == cell:
                return true
    return false

func _move_units(current_state: Dictionary, player_orders: Array, enemy_orders: Array, events: Array) -> void:
    var player_map = _orders_by_unit(player_orders)
    var enemy_map = _orders_by_unit(enemy_orders)
    var movement: Array = []
    for side in ["player", "enemy"]:
        var orders_by_id: Dictionary = player_map if side == "player" else enemy_map
        for unit in current_state["units"][side]:
            var order = _order_for_unit(unit, orders_by_id)
            var current = position_of(unit)
            movement.append({
                "unit": unit,
                "current": current,
                "target": target_position(unit, str(order["move"])),
                "collision": false
            })
    for i in range(movement.size()):
        for j in range(i + 1, movement.size()):
            var first: Dictionary = movement[i]
            var second: Dictionary = movement[j]
            if first["target"] == second["target"] or (first["target"] == second["current"] and second["target"] == first["current"]):
                movement[i]["collision"] = true
                movement[j]["collision"] = true
    for item in movement:
        var unit: Dictionary = item["unit"]
        if bool(item["collision"]):
            _set_position(unit, item["current"])
        else:
            _set_position(unit, item["target"])
    for _iteration in range(movement.size() + 1):
        var changed = false
        for i in range(movement.size()):
            for j in range(i + 1, movement.size()):
                var first: Dictionary = movement[i]
                var second: Dictionary = movement[j]
                if position_of(first["unit"]) == position_of(second["unit"]):
                    _set_position(first["unit"], first["current"])
                    _set_position(second["unit"], second["current"])
                    movement[i]["collision"] = true
                    movement[j]["collision"] = true
                    changed = true
        if not changed:
            break
    var collision = false
    for item in movement:
        if bool(item["collision"]):
            collision = true
    events.append({"type": "movement", "collision": collision})

func _combat(current_state: Dictionary, player_orders: Array, enemy_orders: Array, events: Array) -> void:
    var player_map = _orders_by_unit(player_orders)
    var enemy_map = _orders_by_unit(enemy_orders)
    var damage_by_id = {}
    var attacks: Array = []
    for side in ["player", "enemy"]:
        var other_side = "enemy" if side == "player" else "player"
        var own_orders: Dictionary = player_map if side == "player" else enemy_map
        var opposing_orders: Dictionary = enemy_map if side == "player" else player_map
        for unit in current_state["units"][side]:
            if int(unit["hp"]) <= 0:
                continue
            var order = _order_for_unit(unit, own_orders)
            if str(order["action"]) != "attack":
                continue
            var target = _nearest_unit(current_state["units"][other_side], unit, int(unit["range"]))
            if target.is_empty():
                continue
            var damage = int(unit["damage"])
            var target_order = _order_for_unit(target, opposing_orders)
            if str(target_order["action"]) == "defend":
                damage = 0
            var target_id = str(target["id"])
            damage_by_id[target_id] = int(damage_by_id.get(target_id, 0)) + damage
            attacks.append({
                "attacker_id": str(unit["id"]),
                "target_id": target_id,
                "damage": damage
            })
    for side in ["player", "enemy"]:
        for unit in current_state["units"][side]:
            var id = str(unit["id"])
            if damage_by_id.has(id):
                var new_hp = int(unit["hp"]) - int(damage_by_id[id])
                unit["hp"] = new_hp if new_hp > 0 else 0
    events.append({"type": "combat", "attacks": attacks})

func _nearest_unit(units: Array, from: Dictionary, max_distance: int = 9999) -> Dictionary:
    var best: Dictionary = {}
    var best_distance = 9999
    for candidate in units:
        if int(candidate["hp"]) <= 0:
            continue
        var distance = manhattan(from, candidate)
        if distance > max_distance:
            continue
        if best.is_empty():
            best = candidate
            best_distance = distance
        elif distance < best_distance or (distance == best_distance and str(candidate["id"]) < str(best["id"])):
            best = candidate
            best_distance = distance
    return best

func _step_toward(unit: Dictionary, target: Dictionary) -> String:
    var dx = int(target["x"]) - int(unit["x"])
    var dy = int(target["y"]) - int(unit["y"])
    if dx != 0 and _abs_int(dx) >= _abs_int(dy):
        return "right" if dx > 0 else "left"
    if dy != 0:
        return "down" if dy > 0 else "up"
    return "stay"

func _abs_int(value: int) -> int:
    if value < 0:
        return -value
    return value

func _remove_dead_units(current_state: Dictionary) -> void:
    for side in ["player", "enemy"]:
        var alive: Array = []
        for unit in current_state["units"][side]:
            if int(unit["hp"]) > 0:
                alive.append(unit)
        current_state["units"][side] = alive

func _update_winner(current_state: Dictionary) -> void:
    if current_state["winner"] != "":
        return
    var player_alive = not current_state["units"]["player"].is_empty()
    var enemy_alive = not current_state["units"]["enemy"].is_empty()
    if not player_alive and not enemy_alive:
        current_state["winner"] = "draw"
    elif not enemy_alive:
        current_state["winner"] = "player"
    elif not player_alive:
        current_state["winner"] = "enemy"

func position_of(unit: Dictionary) -> Vector2i:
    return Vector2i(int(unit["x"]), int(unit["y"]))

func _set_position(unit: Dictionary, position: Vector2i) -> void:
    unit["x"] = position.x
    unit["y"] = position.y

func target_position(unit: Dictionary, move: String) -> Vector2i:
    var current = position_of(unit)
    var delta = Vector2i.ZERO
    match move:
        "up":
            delta = Vector2i(0, -1)
        "down":
            delta = Vector2i(0, 1)
        "left":
            delta = Vector2i(-1, 0)
        "right":
            delta = Vector2i(1, 0)
    var target = current + delta
    if _inside_grid(target):
        return target
    return current

func _inside_grid(position: Vector2i) -> bool:
    return position.x >= 0 and position.x < GRID_SIZE and position.y >= 0 and position.y < GRID_SIZE

func manhattan(a: Dictionary, b: Dictionary) -> int:
    var dx = int(a["x"]) - int(b["x"])
    var dy = int(a["y"]) - int(b["y"])
    if dx < 0:
        dx = -dx
    if dy < 0:
        dy = -dy
    return dx + dy
