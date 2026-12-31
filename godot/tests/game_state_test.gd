extends SceneTree

const GameState = preload("res://scripts/game_state.gd")

var failures = 0

func _init() -> void:
    test_multiple_units()
    test_simultaneous_attacks()
    test_defense()
    test_collision()
    test_draw()
    test_recon()
    test_reinforcement_delay()
    test_airstrike_delay()
    if failures == 0:
        print("Godot game state tests passed")
        quit(0)
    else:
        quit(1)

func test_multiple_units() -> void:
    var game = GameState.new()
    var state: Dictionary = game.get_state()
    check(state["units"]["player"].size() == 2, "Player should start with two units")
    check(state["units"]["enemy"].size() == 2, "Enemy should start with two units")
    check(state["units"]["player"][0]["type"] == "infantry", "Player infantry should exist")
    check(state["units"]["player"][1]["type"] == "artillery", "Player artillery should exist")

func test_simultaneous_attacks() -> void:
    var game = GameState.new()
    make_duel(game)
    var events: Array = game.execute_round(
        [order("p_infantry", "stay", "attack")],
        [order("e_infantry", "stay", "attack")]
    )
    var state: Dictionary = game.get_state()
    check(int(state["units"]["player"][0]["hp"]) == 2, "Player should take simultaneous damage")
    check(int(state["units"]["enemy"][0]["hp"]) == 2, "Enemy should take simultaneous damage")
    check(int(state["round"]) == 2, "Round should advance")
    check(events.size() == 2, "Round should emit movement and combat events")

func test_defense() -> void:
    var game = GameState.new()
    make_duel(game)
    game.execute_round(
        [order("p_infantry", "stay", "attack")],
        [order("e_infantry", "stay", "defend")]
    )
    var state: Dictionary = game.get_state()
    check(int(state["units"]["player"][0]["hp"]) == 3, "Defense should block incoming damage")
    check(int(state["units"]["enemy"][0]["hp"]) == 3, "Attack against defense should deal no damage")

func test_collision() -> void:
    var game = GameState.new()
    make_duel(game)
    game.execute_round(
        [order("p_infantry", "right", "defend")],
        [order("e_infantry", "left", "defend")]
    )
    var state: Dictionary = game.get_state()
    check(int(state["units"]["player"][0]["x"]) == 1, "Player should stay after swap collision")
    check(int(state["units"]["enemy"][0]["x"]) == 2, "Enemy should stay after swap collision")

func test_draw() -> void:
    var game = GameState.new()
    make_duel(game)
    game.state["units"]["player"][0]["hp"] = 1
    game.state["units"]["enemy"][0]["hp"] = 1
    game.execute_round(
        [order("p_infantry", "stay", "attack")],
        [order("e_infantry", "stay", "attack")]
    )
    check(game.get_state()["winner"] == "draw", "Lethal simultaneous damage should draw")

func test_recon() -> void:
    var game = GameState.new()
    var result: Dictionary = game.use_commander_ability("player", "recon")
    check(str(result["type"]) == "commander", "Recon should be accepted")
    check(int(game.state["command_points"]["player"]) == 2, "Recon should cost one command point")
    check(bool(game.state["recon"]["player"]), "Recon should reveal enemy orders")
    var second: Dictionary = game.use_commander_ability("player", "reinforcement")
    check(str(second["type"]) == "error", "Commander should act only once per round")

func test_reinforcement_delay() -> void:
    var game = GameState.new()
    game.use_commander_ability("player", "reinforcement")
    check(game.state["units"]["player"].size() == 2, "Reinforcement should not spawn immediately")
    game.execute_round([], [])
    check(game.state["units"]["player"].size() == 2, "Reinforcement should wait one round")
    game.execute_round([], [])
    check(game.state["units"]["player"].size() == 3, "Reinforcement should spawn next round")
    check(game.state["pending_abilities"].is_empty(), "Executed ability should leave the queue")

func test_airstrike_delay() -> void:
    var game = GameState.new()
    var target_id = str(game.state["units"]["enemy"][0]["id"])
    game.use_commander_ability("player", "airstrike", target_id)
    game.execute_round([], [])
    check(int(game.get_unit_by_id(game.state["units"]["enemy"], target_id)["hp"]) == 4, "Airstrike should not hit immediately")
    game.execute_round([], [])
    check(int(game.get_unit_by_id(game.state["units"]["enemy"], target_id)["hp"]) == 2, "Airstrike should hit next round")

func make_duel(game) -> void:
    var player_infantry: Dictionary = game.state["units"]["player"][0]
    var enemy_infantry: Dictionary = game.state["units"]["enemy"][0]
    game.state["units"]["player"] = [player_infantry]
    game.state["units"]["enemy"] = [enemy_infantry]
    player_infantry["x"] = 1
    player_infantry["y"] = 1
    player_infantry["hp"] = 3
    enemy_infantry["x"] = 2
    enemy_infantry["y"] = 1
    enemy_infantry["hp"] = 3

func order(unit_id: String, move: String, action: String) -> Dictionary:
    return {"unit_id": unit_id, "move": move, "action": action}

func check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error(message)
