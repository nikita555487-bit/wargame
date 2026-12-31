extends SceneTree

const GameState = preload("res://scripts/game_state.gd")

var failures := 0

func _init() -> void:
    test_simultaneous_attacks()
    test_defense()
    test_collision()
    test_draw()
    if failures == 0:
        print("Godot game state tests passed")
        quit(0)
    else:
        quit(1)

func test_simultaneous_attacks() -> void:
    var game = GameState.new()
    set_adjacent(game)
    var events: Array = game.execute_round(
        {"move": "stay", "action": "attack"},
        {"move": "stay", "action": "attack"}
    )
    var state: Dictionary = game.get_state()
    check(int(state["player"]["hp"]) == 2, "Player should take simultaneous damage")
    check(int(state["enemy"]["hp"]) == 2, "Enemy should take simultaneous damage")
    check(int(state["round"]) == 2, "Round should advance")
    check(events.size() == 2, "Round should emit movement and combat events")

func test_defense() -> void:
    var game = GameState.new()
    set_adjacent(game)
    game.execute_round(
        {"move": "stay", "action": "attack"},
        {"move": "stay", "action": "defend"}
    )
    var state: Dictionary = game.get_state()
    check(int(state["player"]["hp"]) == 3, "Defense should block incoming damage")
    check(int(state["enemy"]["hp"]) == 3, "Attack against defense should deal no damage")

func test_collision() -> void:
    var game = GameState.new()
    set_adjacent(game)
    game.execute_round(
        {"move": "right", "action": "defend"},
        {"move": "left", "action": "defend"}
    )
    var state: Dictionary = game.get_state()
    check(int(state["player"]["x"]) == 1, "Player should stay after swap collision")
    check(int(state["enemy"]["x"]) == 2, "Enemy should stay after swap collision")

func test_draw() -> void:
    var game = GameState.new()
    set_adjacent(game)
    game.state["player"]["hp"] = 1
    game.state["enemy"]["hp"] = 1
    game.execute_round(
        {"move": "stay", "action": "attack"},
        {"move": "stay", "action": "attack"}
    )
    check(game.get_state()["winner"] == "draw", "Lethal simultaneous damage should draw")

func set_adjacent(game) -> void:
    game.state["player"] = {"x": 1, "y": 1, "hp": 3}
    game.state["enemy"] = {"x": 2, "y": 1, "hp": 3}

func check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error(message)
