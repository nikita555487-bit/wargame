extends RefCounted

const GRID_SIZE := 5
const VALID_MOVES := ["up", "down", "left", "right", "stay"]
const VALID_ACTIONS := ["attack", "defend"]

var state: Dictionary

func _init() -> void:
    new_game()

func get_state() -> Dictionary:
    return state

func new_game() -> void:
    state = {
        "round": 1,
        "winner": "",
        "player": {"x": 0, "y": 2, "hp": 3},
        "enemy": {"x": 4, "y": 2, "hp": 3}
    }

func choose_ai_order() -> Dictionary:
    var player: Dictionary = state["player"]
    var enemy: Dictionary = state["enemy"]
    var distance := manhattan(player, enemy)

    if distance <= 2:
        return {"move": "stay", "action": "attack"}

    var dx := int(player["x"]) - int(enemy["x"])
    var dy := int(player["y"]) - int(enemy["y"])
    var move := "stay"
    var abs_dx := dx if dx >= 0 else -dx
    var abs_dy := dy if dy >= 0 else -dy

    if dx != 0 and abs_dx >= abs_dy:
        move = "right" if dx > 0 else "left"
    elif dy != 0:
        move = "down" if dy > 0 else "up"

    return {"move": move, "action": "attack"}

func execute_round(player_order: Dictionary, enemy_order: Dictionary) -> Array:
    var events: Array = []
    if state["winner"] != "":
        return events
    if not VALID_MOVES.has(player_order.get("move", "")) or not VALID_MOVES.has(enemy_order.get("move", "")):
        push_error("Invalid move")
        return events
    if not VALID_ACTIONS.has(player_order.get("action", "")) or not VALID_ACTIONS.has(enemy_order.get("action", "")):
        push_error("Invalid combat action")
        return events

    var player: Dictionary = state["player"]
    var enemy: Dictionary = state["enemy"]
    var player_position := position_of(player)
    var enemy_position := position_of(enemy)
    var player_target := target_position(player, player_order["move"])
    var enemy_target := target_position(enemy, enemy_order["move"])
    var collision := player_target == enemy_target or (player_target == enemy_position and enemy_target == player_position)
    var next_player: Dictionary = player.duplicate()
    var next_enemy: Dictionary = enemy.duplicate()

    if collision:
        next_player["x"] = player["x"]
        next_player["y"] = player["y"]
        next_enemy["x"] = enemy["x"]
        next_enemy["y"] = enemy["y"]
    else:
        next_player["x"] = player_target.x
        next_player["y"] = player_target.y
        next_enemy["x"] = enemy_target.x
        next_enemy["y"] = enemy_target.y

    var next_state: Dictionary = state.duplicate(true)
    next_state["player"] = next_player
    next_state["enemy"] = next_enemy
    var distance := manhattan(next_player, next_enemy)
    var damage := {"player": 0, "enemy": 0}

    if distance == 1:
        if player_order["action"] == "attack":
            damage["enemy"] = 0 if enemy_order["action"] == "defend" else 1
        if enemy_order["action"] == "attack":
            damage["player"] = 0 if player_order["action"] == "defend" else 1

    var player_hp := int(next_player["hp"]) - int(damage["player"])
    var enemy_hp := int(next_enemy["hp"]) - int(damage["enemy"])
    next_player["hp"] = player_hp if player_hp >= 0 else 0
    next_enemy["hp"] = enemy_hp if enemy_hp >= 0 else 0
    next_state["player"] = next_player
    next_state["enemy"] = next_enemy

    events.append({"type": "movement", "collision": collision})
    events.append({"type": "combat", "distance": distance, "damage": damage})

    var player_down := int(next_player["hp"]) == 0
    var enemy_down := int(next_enemy["hp"]) == 0
    if player_down or enemy_down:
        if player_down and enemy_down:
            next_state["winner"] = "draw"
        elif player_down:
            next_state["winner"] = "enemy"
        else:
            next_state["winner"] = "player"
    else:
        next_state["round"] = int(state["round"]) + 1

    state = next_state
    return events

func position_of(unit: Dictionary) -> Vector2i:
    return Vector2i(int(unit["x"]), int(unit["y"]))

func target_position(unit: Dictionary, move: String) -> Vector2i:
    var current := position_of(unit)
    var delta := Vector2i.ZERO
    match move:
        "up":
            delta = Vector2i(0, -1)
        "down":
            delta = Vector2i(0, 1)
        "left":
            delta = Vector2i(-1, 0)
        "right":
            delta = Vector2i(1, 0)
    var target := current + delta
    if _inside_grid(target):
        return target
    return current

func _inside_grid(position: Vector2i) -> bool:
    return position.x >= 0 and position.x < GRID_SIZE and position.y >= 0 and position.y < GRID_SIZE

func manhattan(a: Dictionary, b: Dictionary) -> int:
    var dx := int(a["x"]) - int(b["x"])
    var dy := int(a["y"]) - int(b["y"])
    if dx < 0:
        dx = -dx
    if dy < 0:
        dy = -dy
    return dx + dy
