extends RefCounted

const Catalog = preload("res://scripts/unit_catalog.gd")
const GRID_SIZE = 7
const VALID_MOVES = ["up", "down", "left", "right", "stay"]
const PHASES = ["commander", "maneuver", "attack", "round_end"]
const VALID_ACTIONS = ["attack", "defend", "remove_wreck"]
const VALID_ABILITIES = ["recon", "reinforcement", "airstrike"]
const ABILITY_COSTS = {"recon": 1, "reinforcement": 2, "airstrike": 2}
const AIRSTRIKE_DAMAGE = 20

var state: Dictionary

func _init() -> void:
    new_game()

func get_state() -> Dictionary:
    return state

func advance_phase() -> Dictionary:
    if state["winner"] != "":
        return {"type": "error", "message": "Бой уже завершён"}
    var current_index = PHASES.find(str(state["phase"]))
    if current_index < 0 or current_index >= PHASES.size() - 1:
        return {"type": "error", "message": "Сейчас нельзя перейти к следующей фазе"}
    state["phase"] = PHASES[current_index + 1]
    return {"type": "success", "phase": state["phase"]}

func new_game() -> void:
    var squad: Array = Catalog.default_squad("steel")
    start_battle(squad, squad.duplicate(), [], [], "steel", "steel")

func start_battle(player_squad: Array, enemy_squad: Array, player_positions: Array = [], enemy_positions: Array = [], player_faction: String = "steel", enemy_faction: String = "steel") -> Dictionary:
    if not Catalog.has_faction(player_faction) or not Catalog.has_faction(enemy_faction):
        return {"type": "error", "message": "Неизвестная фракция"}
    if not Catalog.valid_squad(player_squad, player_faction) or not Catalog.valid_squad(enemy_squad, enemy_faction):
        return {"type": "error", "message": "Отряд пуст, превышает бюджет 1000 или содержит чужой юнит"}
    if not _valid_positions(player_squad, player_positions, "player"):
        return {"type": "error", "message": "Некорректная стартовая зона игрока"}
    if not _valid_positions(enemy_squad, enemy_positions, "enemy"):
        return {"type": "error", "message": "Некорректная стартовая зона противника"}
    state = {
        "round": 1,
        "phase": "commander",
        "winner": "",
        "factions": {"player": player_faction, "enemy": enemy_faction},
        "units": {"player": [], "enemy": []},
        "wrecks": [],
        "command_points": {"player": 3, "enemy": 3},
        "commander_used": {"player": false, "enemy": false},
        "recon": {"player": false, "enemy": false},
        "pending_abilities": [],
        "next_unit_id": 1
    }
    _add_squad("player", player_squad, player_positions, player_faction)
    _add_squad("enemy", enemy_squad, enemy_positions, enemy_faction)
    _update_winner(state)
    return {"type": "success"}

func _valid_positions(squad: Array, positions: Array, side: String) -> bool:
    if positions.is_empty():
        return true
    if positions.size() != squad.size():
        return false
    var seen: Array = []
    for position in positions:
        if typeof(position) != TYPE_VECTOR2I:
            return false
        var cell: Vector2i = position
        if not _inside_grid(cell) or not _in_deployment_zone(side, cell):
            return false
        if seen.has(cell):
            return false
        seen.append(cell)
    return true

func _add_squad(side: String, squad: Array, positions: Array, faction_id: String) -> void:
    for index in range(squad.size()):
        var cell: Vector2i
        if index < positions.size():
            cell = positions[index]
        else:
            cell = _auto_deployment_cell(side)
        var id = "%s_%d" % [side, int(state["next_unit_id"])]
        state["next_unit_id"] = int(state["next_unit_id"]) + 1
        var unit: Dictionary = make_unit(id, str(squad[index]), cell.x, cell.y, faction_id)
        unit["side"] = side
        unit["faction"] = faction_id
        state["units"][side].append(unit)

func _auto_deployment_cell(side: String) -> Vector2i:
    var cells: Array = _deployment_cells(side)
    for cell in cells:
        var candidate: Vector2i = cell
        if not _is_cell_occupied(state, candidate) and _wreck_at(state, candidate).is_empty():
            return candidate
    if cells.is_empty():
        return Vector2i.ZERO
    return cells[0]

func _deployment_cells(side: String) -> Array:
    var cells: Array = []
    if side == "player":
        for x in range(0, 2):
            for y in range(GRID_SIZE):
                cells.append(Vector2i(x, y))
    else:
        for x in range(GRID_SIZE - 2, GRID_SIZE):
            for y in range(GRID_SIZE):
                cells.append(Vector2i(x, y))
    return cells

func _in_deployment_zone(side: String, cell: Vector2i) -> bool:
    if side == "player":
        return cell.x >= 0 and cell.x < 2
    return cell.x >= GRID_SIZE - 2 and cell.x < GRID_SIZE

func make_unit(id: String, unit_type: String, x: int, y: int, faction_id: String = "steel") -> Dictionary:
    var unit_template: Dictionary = Catalog.template(unit_type, faction_id)
    if unit_template.is_empty():
        return {}
    var weapons: Array = unit_template["weapons"].duplicate(true)
    var first_weapon: Dictionary = weapons[0]
    return {
        "id": id,
        "type": unit_type,
        "faction": faction_id,
        "name": str(unit_template["name"]),
        "short": str(unit_template["short"]),
        "x": x,
        "y": y,
        "hp": int(unit_template["hp"]),
        "max_hp": int(unit_template["hp"]),
        "speed": int(unit_template["speed"]),
        "defense": int(unit_template["defense"]),
        "vision": int(unit_template["vision"]),
        "mass": int(unit_template["mass"]),
        "vehicle": bool(unit_template.get("vehicle", false)),
        "wreck": bool(unit_template.get("wreck", false)),
        "cost": int(unit_template["cost"]),
        "max_fighters": int(unit_template["fighters"]),
        "weapons": weapons,
        "weapon_id": str(first_weapon["id"]),
        "damage": int(first_weapon["damage"]),
        "range": int(first_weapon["range"])
    }

func get_unit_by_id(units: Array, id: String) -> Dictionary:
    for unit in units:
        if str(unit["id"]) == id and int(unit["hp"]) > 0:
            return unit
    return {}

func alive_fighters(unit: Dictionary) -> int:
    var hp: int = int(unit["hp"])
    if hp <= 0:
        return 0
    var max_fighters: int = int(unit.get("max_fighters", 1))
    if max_fighters <= 1:
        return 1
    var hp_per_fighter = float(unit["max_hp"]) / float(max_fighters)
    var result = int(ceil(float(hp) / hp_per_fighter))
    return clampi(result, 0, max_fighters)

func firepower_ratio(unit: Dictionary) -> float:
    var max_fighters: int = int(unit.get("max_fighters", 1))
    if max_fighters <= 0:
        return 0.0
    return float(alive_fighters(unit)) / float(max_fighters)

func get_weapon(unit: Dictionary, weapon_id: String = "") -> Dictionary:
    var weapons: Array = unit.get("weapons", [])
    if weapons.is_empty():
        return {}
    var requested = weapon_id
    if requested == "":
        requested = str(unit.get("weapon_id", ""))
    for weapon in weapons:
        if str(weapon["id"]) == str(requested):
            return weapon
    if weapon_id != "":
        return {}
    return weapons[0]

func get_visible_units(viewer_side: String) -> Array:
    return _visible_units_in_state(state, viewer_side)

func _visible_units_in_state(current_state: Dictionary, viewer_side: String) -> Array:
    var opponent = "enemy" if viewer_side == "player" else "player"
    if bool(current_state["recon"][viewer_side]):
        return current_state["units"][opponent].duplicate()
    var visible: Array = []
    for candidate in current_state["units"][opponent]:
        if int(candidate["hp"]) <= 0:
            continue
        for own_unit in current_state["units"][viewer_side]:
            if int(own_unit["hp"]) <= 0:
                continue
            if manhattan(own_unit, candidate) <= int(own_unit["vision"]):
                visible.append(candidate)
                break
    return visible

func use_commander_ability(side: String, ability: String, target_id: String = "") -> Dictionary:
    if state["winner"] != "":
        return _ability_error("Бой уже завершён")
    if str(state["phase"]) != "commander":
        return _ability_error("Сейчас не фаза командира")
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
        if side == "player" and not _contains_unit(get_visible_units(side), target_id):
            return _ability_error("Цель авиаудара должна быть видима")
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

func _contains_unit(units: Array, id: String) -> bool:
    for unit in units:
        if str(unit["id"]) == id:
            return true
    return false

func _ability_error(message: String) -> Dictionary:
    return {"type": "error", "message": message}

func choose_ai_orders() -> Array:
    var orders: Array = []
    for unit in state["units"]["enemy"]:
        if int(unit["hp"]) <= 0:
            continue
        var weapon: Dictionary = get_weapon(unit)
        var order = {
            "unit_id": str(unit["id"]),
            "move": "stay",
            "action": "attack",
            "target_id": "",
            "weapon_id": str(weapon.get("id", ""))
        }
        var target = _nearest_unit(state["units"]["player"], unit)
        if target.is_empty():
            order["action"] = "defend"
        else:
            order["target_id"] = str(target["id"])
            if manhattan(unit, target) > int(weapon["range"]):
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
    if round_number >= 2 and command_points >= 2 and not state["units"]["enemy"].is_empty():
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
    _remove_dead_units(next_state, events)
    _update_winner(next_state)
    if next_state["winner"] != "":
        state = next_state
        return events
    next_state["phase"] = "maneuver"
    _move_units(next_state, player_orders, enemy_orders, events)
    next_state["phase"] = "attack"
    _resolve_wreck_removal(next_state, player_orders, enemy_orders, events)
    _resolve_crush(next_state, events)
    _remove_dead_units(next_state, events)
    _combat(next_state, player_orders, enemy_orders, events)
    _remove_dead_units(next_state, events)
    _update_winner(next_state)
    if next_state["winner"] == "":
        next_state["round"] = int(next_state["round"]) + 1
        next_state["command_points"] = {"player": 3, "enemy": 3}
        next_state["commander_used"] = {"player": false, "enemy": false}
        next_state["recon"] = {"player": false, "enemy": false}
        next_state["phase"] = "commander"
    else:
        next_state["phase"] = "round_end"
    events.append({
        "type": "round_end",
        "round": int(next_state["round"]),
        "winner": str(next_state["winner"])
    })
    state = next_state
    return events

func _valid_orders(orders: Array, units: Array) -> bool:
    var ids: Array = []
    for order in orders:
        if typeof(order) != TYPE_DICTIONARY or not order.has("unit_id"):
            return false
        var id = str(order["unit_id"])
        if ids.has(id):
            return false
        var unit = get_unit_by_id(units, id)
        if unit.is_empty():
            return false
        if not VALID_MOVES.has(str(order.get("move", "stay"))):
            return false
        if order.has("move_to") and typeof(order["move_to"]) != TYPE_VECTOR2I:
            return false
        var action = str(order.get("action", "defend"))
        if not VALID_ACTIONS.has(action):
            return false
        if action == "attack" and get_weapon(unit, str(order.get("weapon_id", ""))).is_empty():
            return false
        ids.append(id)
    return true

func _orders_by_unit(orders: Array) -> Dictionary:
    var result = {}
    for order in orders:
        if typeof(order) == TYPE_DICTIONARY and order.has("unit_id"):
            result[str(order["unit_id"])] = order
    return result

func _order_for_unit(unit: Dictionary, orders_by_id: Dictionary) -> Dictionary:
    var id = str(unit["id"])
    if orders_by_id.has(id):
        return orders_by_id[id]
    return {
        "unit_id": id,
        "move": "stay",
        "action": "defend",
        "target_id": "",
        "weapon_id": str(unit.get("weapon_id", ""))
    }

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
            events.append({
                "type": "ability",
                "side": side,
                "ability": ability_type,
                "success": true,
                "unit_id": unit["id"],
                "unit_name": unit["name"]
            })
    elif ability_type == "airstrike":
        var opponent = "enemy" if side == "player" else "player"
        var target = get_unit_by_id(current_state["units"][opponent], str(ability.get("target_id", "")))
        if target.is_empty():
            events.append({"type": "ability", "side": side, "ability": ability_type, "success": false})
        else:
            target["hp"] = maxi(0, int(target["hp"]) - AIRSTRIKE_DAMAGE)
            events.append({
                "type": "ability",
                "side": side,
                "ability": ability_type,
                "success": true,
                "target_id": target["id"],
                "target_name": target["name"],
                "damage": AIRSTRIKE_DAMAGE
            })

func _spawn_unit(current_state: Dictionary, side: String) -> Dictionary:
    var faction_id = str(current_state["factions"][side])
    var unit_type = Catalog.reinforcement_unit(faction_id)
    if unit_type == "":
        return {}
    for cell in _deployment_cells(side):
        var candidate: Vector2i = cell
        if _is_cell_occupied(current_state, candidate) or not _wreck_at(current_state, candidate).is_empty():
            continue
        var id = "%s_reinforcement_%d" % [side, int(current_state["next_unit_id"])]
        current_state["next_unit_id"] = int(current_state["next_unit_id"]) + 1
        var unit = make_unit(id, unit_type, candidate.x, candidate.y, faction_id)
        unit["side"] = side
        unit["faction"] = faction_id
        current_state["units"][side].append(unit)
        return unit
    return {}

func _is_cell_occupied(current_state: Dictionary, cell: Vector2i) -> bool:
    for side in ["player", "enemy"]:
        for unit in current_state["units"][side]:
            if int(unit["hp"]) > 0 and position_of(unit) == cell:
                return true
    return false

func _units_at(current_state: Dictionary, cell: Vector2i) -> Array:
    var result: Array = []
    for side in ["player", "enemy"]:
        for unit in current_state["units"][side]:
            if int(unit["hp"]) > 0 and position_of(unit) == cell:
                result.append(unit)
    return result

func _wreck_at(current_state: Dictionary, cell: Vector2i) -> Dictionary:
    for wreck in current_state["wrecks"]:
        if Vector2i(int(wreck["x"]), int(wreck["y"])) == cell:
            return wreck
    return {}

func _direction_vector(move: String) -> Vector2i:
    match move:
        "up":
            return Vector2i(0, -1)
        "down":
            return Vector2i(0, 1)
        "left":
            return Vector2i(-1, 0)
        "right":
            return Vector2i(1, 0)
    return Vector2i.ZERO

func _movement_target(current_state: Dictionary, unit: Dictionary, move: String) -> Vector2i:
    var direction: Vector2i = _direction_vector(move)
    var target: Vector2i = position_of(unit)
    for _step in range(int(unit["speed"])):
        var next: Vector2i = target + direction
        if direction == Vector2i.ZERO or not _inside_grid(next):
            break
        if not _wreck_at(current_state, next).is_empty():
            break
        var occupants: Array = _units_at(current_state, next)
        var can_enter = true
        for occupant in occupants:
            if str(occupant["id"]) != str(unit["id"]) and not _can_crush(unit, occupant):
                can_enter = false
                break
        if not can_enter:
            break
        target = next
        if not occupants.is_empty():
            break
    return target

func get_movement_targets(unit: Dictionary) -> Array:
    return _get_movement_targets(state, unit)

func _get_movement_targets(current_state: Dictionary, unit: Dictionary) -> Array:
    if unit.is_empty() or int(unit["hp"]) <= 0:
        return []
    var targets: Array = [position_of(unit)]
    for move in ["up", "down", "left", "right"]:
        var direction: Vector2i = _direction_vector(str(move))
        var target: Vector2i = position_of(unit)
        for _step in range(int(unit["speed"])):
            var next: Vector2i = target + direction
            if not _inside_grid(next) or not _wreck_at(current_state, next).is_empty():
                break
            var occupants: Array = _units_at(current_state, next)
            var can_enter = true
            for occupant in occupants:
                if str(occupant["id"]) != str(unit["id"]) and not _can_crush(unit, occupant):
                    can_enter = false
                    break
            if not can_enter:
                break
            target = next
            targets.append(target)
            if not occupants.is_empty():
                break
    return targets

func _movement_target_for_order(current_state: Dictionary, unit: Dictionary, order: Dictionary) -> Vector2i:
    if not order.has("move_to"):
        return _movement_target(current_state, unit, str(order.get("move", "stay")))
    var desired_value = order["move_to"]
    if typeof(desired_value) != TYPE_VECTOR2I:
        return position_of(unit)
    var desired: Vector2i = desired_value
    var current: Vector2i = position_of(unit)
    if desired == current:
        return current
    if _direction_between_positions(current, desired) == Vector2i.ZERO:
        return current
    if not _get_movement_targets(current_state, unit).has(desired):
        return current
    return desired

func _direction_between_positions(from: Vector2i, to: Vector2i) -> Vector2i:
    if from == to:
        return Vector2i.ZERO
    if from.y == to.y:
        if to.x > from.x:
            return Vector2i(1, 0)
        return Vector2i(-1, 0)
    if from.x == to.x:
        if to.y > from.y:
            return Vector2i(0, 1)
        return Vector2i(0, -1)
    return Vector2i.ZERO

func _is_vehicle(unit: Dictionary) -> bool:
    if unit.has("vehicle"):
        return bool(unit["vehicle"])
    return str(unit["type"]) in ["light_vehicle", "medium_vehicle", "heavy_vehicle"]

func _can_crush(vehicle: Dictionary, other: Dictionary) -> bool:
    return _is_vehicle(vehicle) and int(vehicle["mass"]) > int(other["mass"])

func _move_units(current_state: Dictionary, player_orders: Array, enemy_orders: Array, events: Array) -> void:
    var player_map = _orders_by_unit(player_orders)
    var enemy_map = _orders_by_unit(enemy_orders)
    var movement: Array = []
    for side in ["player", "enemy"]:
        var orders_by_id: Dictionary = player_map if side == "player" else enemy_map
        for unit in current_state["units"][side]:
            if int(unit["hp"]) <= 0:
                continue
            var order = _order_for_unit(unit, orders_by_id)
            var current: Vector2i = position_of(unit)
            movement.append({
                "unit": unit,
                "current": current,
                "target": _movement_target_for_order(current_state, unit, order),
                "collision": false
            })
    for i in range(movement.size()):
        for j in range(i + 1, movement.size()):
            var first: Dictionary = movement[i]
            var second: Dictionary = movement[j]
            var collision = false
            if first["target"] == second["target"]:
                var allowed_crush = false
                if first["target"] == first["current"] and _can_crush(second["unit"], first["unit"]):
                    allowed_crush = true
                if second["target"] == second["current"] and _can_crush(first["unit"], second["unit"]):
                    allowed_crush = true
                if not allowed_crush:
                    collision = true
            elif first["target"] == second["current"] and second["target"] == first["current"]:
                collision = true
            if collision:
                movement[i]["collision"] = true
                movement[j]["collision"] = true
    for item in movement:
        if not bool(item["collision"]):
            _set_position(item["unit"], item["target"])
    for _iteration in range(movement.size() + 1):
        var changed = false
        for i in range(movement.size()):
            for j in range(i + 1, movement.size()):
                var first: Dictionary = movement[i]
                var second: Dictionary = movement[j]
                if position_of(first["unit"]) == position_of(second["unit"]):
                    var allowed_crush = _can_crush(first["unit"], second["unit"]) or _can_crush(second["unit"], first["unit"])
                    if not allowed_crush:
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

func _resolve_wreck_removal(current_state: Dictionary, player_orders: Array, enemy_orders: Array, events: Array) -> void:
    var player_map = _orders_by_unit(player_orders)
    var enemy_map = _orders_by_unit(enemy_orders)
    for side in ["player", "enemy"]:
        var orders_by_id: Dictionary = player_map if side == "player" else enemy_map
        for unit in current_state["units"][side]:
            if int(unit["hp"]) <= 0:
                continue
            var order = _order_for_unit(unit, orders_by_id)
            if str(order["action"]) != "remove_wreck":
                continue
            var best_index = -1
            var best_distance = 9999
            for index in range(current_state["wrecks"].size()):
                var wreck: Dictionary = current_state["wrecks"][index]
                var wreck_position = Vector2i(int(wreck["x"]), int(wreck["y"]))
                var distance = absi(wreck_position.x - position_of(unit).x) + absi(wreck_position.y - position_of(unit).y)
                if distance <= 1 and distance < best_distance:
                    best_index = index
                    best_distance = distance
            if best_index >= 0:
                var removed: Dictionary = current_state["wrecks"][best_index]
                current_state["wrecks"].remove_at(best_index)
                events.append({"type": "wreck_removed", "unit_id": unit["id"], "wreck_id": removed["id"]})
            else:
                events.append({"type": "wreck_removed", "unit_id": unit["id"], "wreck_id": "", "success": false})

func _resolve_crush(current_state: Dictionary, events: Array) -> void:
    var damage_by_id = {}
    var crushes: Array = []
    for side in ["player", "enemy"]:
        for vehicle in current_state["units"][side]:
            if int(vehicle["hp"]) <= 0 or not _is_vehicle(vehicle):
                continue
            for target_side in ["player", "enemy"]:
                for target in current_state["units"][target_side]:
                    if str(target["id"]) == str(vehicle["id"]) or int(target["hp"]) <= 0:
                        continue
                    if position_of(vehicle) != position_of(target) or not _can_crush(vehicle, target):
                        continue
                    var damage = maxi(1, int(vehicle["mass"]) - int(target["defense"]))
                    var target_id = str(target["id"])
                    damage_by_id[target_id] = int(damage_by_id.get(target_id, 0)) + damage
                    crushes.append({
                        "attacker_id": vehicle["id"],
                        "attacker_name": vehicle["name"],
                        "target_id": target["id"],
                        "target_name": target["name"],
                        "damage": damage
                    })
    for side in ["player", "enemy"]:
        for unit in current_state["units"][side]:
            var id = str(unit["id"])
            if damage_by_id.has(id):
                unit["hp"] = maxi(0, int(unit["hp"]) - int(damage_by_id[id]))
    if not crushes.is_empty():
        events.append({"type": "crush", "attacks": crushes})

func _combat(current_state: Dictionary, player_orders: Array, enemy_orders: Array, events: Array) -> void:
    var player_map = _orders_by_unit(player_orders)
    var enemy_map = _orders_by_unit(enemy_orders)
    var damage_by_id = {}
    var attacks: Array = []
    for side in ["player", "enemy"]:
        var own_orders: Dictionary = player_map if side == "player" else enemy_map
        var opposing_orders: Dictionary = enemy_map if side == "player" else player_map
        for unit in current_state["units"][side]:
            if int(unit["hp"]) <= 0:
                continue
            var order = _order_for_unit(unit, own_orders)
            if str(order["action"]) != "attack":
                continue
            var weapon: Dictionary = get_weapon(unit, str(order.get("weapon_id", "")))
            if weapon.is_empty():
                continue
            var target: Dictionary = {}
            var target_id = str(order.get("target_id", ""))
            var visible_targets: Array = _visible_units_in_state(current_state, side)
            if target_id != "":
                target = get_unit_by_id(visible_targets, target_id)
            else:
                target = _nearest_unit(visible_targets, unit, int(weapon["range"]))
            if target.is_empty() or manhattan(unit, target) > int(weapon["range"]):
                continue
            var target_order = _order_for_unit(target, opposing_orders)
            var damage = 0
            if str(target_order["action"]) != "defend":
                var raw_damage = int(round(float(weapon["damage"]) * firepower_ratio(unit)))
                damage = maxi(1, raw_damage - int(target["defense"]))
            var id = str(target["id"])
            damage_by_id[id] = int(damage_by_id.get(id, 0)) + damage
            attacks.append({
                "attacker_id": unit["id"],
                "attacker_name": unit["name"],
                "target_id": target["id"],
                "target_name": target["name"],
                "weapon_name": weapon["name"],
                "damage": damage
            })
    for side in ["player", "enemy"]:
        for unit in current_state["units"][side]:
            var id = str(unit["id"])
            if damage_by_id.has(id):
                unit["hp"] = maxi(0, int(unit["hp"]) - int(damage_by_id[id]))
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

func _remove_dead_units(current_state: Dictionary, events: Array) -> void:
    for side in ["player", "enemy"]:
        var alive: Array = []
        for unit in current_state["units"][side]:
            if int(unit["hp"]) > 0:
                alive.append(unit)
            elif bool(unit.get("wreck", false)) or str(unit["type"]) == "heavy_vehicle":
                _add_wreck(current_state, unit)
                events.append({
                    "type": "wreck",
                    "unit_id": unit["id"],
                    "unit_name": unit["name"],
                    "x": unit["x"],
                    "y": unit["y"]
                })
        current_state["units"][side] = alive

func _add_wreck(current_state: Dictionary, unit: Dictionary) -> void:
    var cell = position_of(unit)
    if not _wreck_at(current_state, cell).is_empty():
        return
    var id = "wreck_%d" % int(current_state["next_unit_id"])
    current_state["next_unit_id"] = int(current_state["next_unit_id"]) + 1
    current_state["wrecks"].append({
        "id": id,
        "x": cell.x,
        "y": cell.y,
        "side": str(unit.get("side", ""))
    })

func _update_winner(current_state: Dictionary) -> void:
    if current_state["winner"] != "":
        return
    var player_alive = _has_alive_units(current_state["units"]["player"])
    var enemy_alive = _has_alive_units(current_state["units"]["enemy"])
    if not player_alive and not enemy_alive:
        current_state["winner"] = "draw"
    elif not enemy_alive:
        current_state["winner"] = "player"
    elif not player_alive:
        current_state["winner"] = "enemy"

func _has_alive_units(units: Array) -> bool:
    for unit in units:
        if int(unit["hp"]) > 0:
            return true
    return false

func position_of(unit: Dictionary) -> Vector2i:
    return Vector2i(int(unit["x"]), int(unit["y"]))

func _set_position(unit: Dictionary, position: Vector2i) -> void:
    unit["x"] = position.x
    unit["y"] = position.y

func target_position(unit: Dictionary, move: String) -> Vector2i:
    var target: Vector2i = position_of(unit) + _direction_vector(move)
    if _inside_grid(target):
        return target
    return position_of(unit)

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
