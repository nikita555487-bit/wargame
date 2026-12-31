extends SceneTree

const GameState = preload("res://scripts/game_state.gd")
const Catalog = preload("res://scripts/unit_catalog.gd")

var failures = 0

func _init() -> void:
    test_catalog_and_budget()
    test_second_faction()
    test_second_faction_rules()
    test_deployment_and_stats()
    test_phase_flow()
    test_simultaneous_attacks()
    test_defense()
    test_range_and_target()
    test_movement_speed_and_collision()
    test_click_movement_target()
    test_crush()
    test_infantry_fighters()
    test_heavy_wreck()
    test_fog_and_recon()
    test_hidden_target()
    test_reinforcement_delay()
    test_airstrike_delay()
    if failures == 0:
        print("Godot game state tests passed")
        quit(0)
    else:
        quit(1)

func test_catalog_and_budget() -> void:
    var squad: Array = ["medium_vehicle", "heavy_vehicle", "light_infantry", "heavy_infantry"]
    check(Catalog.squad_cost(squad) == 1000, "Example squad should cost exactly 1000")
    check(Catalog.valid_squad(squad), "Example squad should be valid")
    check(not Catalog.valid_squad([]), "Empty squad should be invalid")
    check(not Catalog.valid_squad(["heavy_vehicle", "heavy_vehicle", "heavy_vehicle"]), "Over-budget squad should be invalid")
    var medium: Dictionary = Catalog.template("medium_vehicle")
    check(int(medium["hp"]) == 70 and int(medium["mass"]) == 10, "Medium vehicle stats should use the agreed values")

func test_second_faction() -> void:
    check(Catalog.has_faction("ashen"), "Second faction should exist")
    check(Catalog.unit_ids("ashen").size() == 6, "Second faction should have six unique units")
    var squad: Array = Catalog.default_squad("ashen")
    check(Catalog.squad_cost(squad, "ashen") == 1000, "Second faction default squad should cost 1000")
    check(Catalog.valid_squad(squad, "ashen"), "Second faction default squad should be valid")
    check(not Catalog.valid_squad(squad, "steel"), "Units from another faction should be rejected")
    check(not Catalog.valid_squad(["light_infantry"], "ashen"), "First faction units should not enter second faction squad")
    var colossus: Dictionary = Catalog.template("ash_colossus", "ashen")
    check(int(colossus["mass"]) == 25 and bool(colossus["wreck"]), "Ash colossus should have unique mass and wreck rules")
    var game = GameState.new()
    var result: Dictionary = game.start_battle(
        ["light_infantry"], ["ash_raiders"], [Vector2i(0, 0)], [Vector2i(6, 0)], "steel", "ashen"
    )
    check(str(result["type"]) == "success", "Different faction squads should be able to fight")
    var state: Dictionary = game.get_state()
    check(str(state["factions"]["player"]) == "steel" and str(state["factions"]["enemy"]) == "ashen", "Battle should store both factions")
    check(str(state["units"]["enemy"][0]["faction"]) == "ashen", "Enemy unit should belong to second faction")
    var invalid_game = GameState.new()
    var invalid: Dictionary = invalid_game.start_battle(["ash_raiders"], ["light_infantry"], [], [], "steel", "steel")
    check(str(invalid["type"]) == "error", "Cross-faction squad should be rejected by battle setup")

func test_second_faction_rules() -> void:
    var reinforcement_game = GameState.new()
    reinforcement_game.start_battle(["ash_raiders"], ["light_infantry"], [Vector2i(0, 0)], [Vector2i(6, 6)], "ashen", "steel")
    reinforcement_game.use_commander_ability("player", "reinforcement")
    reinforcement_game.execute_round([], [])
    reinforcement_game.execute_round([], [])
    check(reinforcement_game.state["units"]["player"].size() == 2, "Second faction reinforcement should spawn")
    var spawned: Dictionary = reinforcement_game.state["units"]["player"][1]
    check(str(spawned["type"]) == "ash_raiders" and str(spawned["faction"]) == "ashen", "Reinforcement should use second faction infantry")

    var crush_game = GameState.new()
    crush_game.start_battle(["ash_colossus"], ["ash_raiders"], [Vector2i(1, 1)], [Vector2i(5, 1)], "ashen", "ashen")
    var vehicle: Dictionary = crush_game.state["units"]["player"][0]
    var infantry: Dictionary = crush_game.state["units"]["enemy"][0]
    infantry["x"] = 2
    infantry["y"] = 1
    crush_game.execute_round(
        [order(str(vehicle["id"]), "right", "defend")],
        [order(str(infantry["id"]), "stay", "defend")]
    )
    vehicle = crush_game.get_unit_by_id(crush_game.state["units"]["player"], str(vehicle["id"]))
    infantry = crush_game.get_unit_by_id(crush_game.state["units"]["enemy"], str(infantry["id"]))
    check(crush_game.position_of(vehicle) == crush_game.position_of(infantry), "Second faction vehicle should crush lighter infantry")
    check(int(infantry["hp"]) == 15, "Second faction crush should use unique vehicle mass")
    vehicle["hp"] = 0
    crush_game.execute_round([], [])
    check(crush_game.state["wrecks"].size() == 1, "Second faction heavy vehicle should leave a wreck")

func test_deployment_and_stats() -> void:
    var game = GameState.new()
    var result: Dictionary = game.start_battle(
        ["light_infantry", "medium_vehicle"],
        ["artillery"],
        [Vector2i(0, 0), Vector2i(1, 0)],
        [Vector2i(6, 0)]
    )
    check(str(result["type"]) == "success", "Valid deployment should start")
    var state: Dictionary = game.get_state()
    check(state["units"]["player"].size() == 2, "Both squad units should be deployed")
    check(game.position_of(state["units"]["player"][1]) == Vector2i(1, 0), "Deployment position should be preserved")
    check(int(state["units"]["player"][1]["speed"]) == 2, "Medium vehicle should have speed 2")
    check(int(state["units"]["player"][0]["max_fighters"]) == 4, "Light infantry should have four fighters")

func test_phase_flow() -> void:
    var game = GameState.new()
    check(str(game.state["phase"]) == "commander", "Battle should start in commander phase")
    var first: Dictionary = game.advance_phase()
    check(str(first["type"]) == "success" and str(game.state["phase"]) == "maneuver", "Commander phase should lead to maneuver")
    game.advance_phase()
    check(str(game.state["phase"]) == "attack", "Maneuver phase should lead to attack")
    game.advance_phase()
    check(str(game.state["phase"]) == "round_end", "Attack phase should lead to round end")
    var last: Dictionary = game.advance_phase()
    check(str(last["type"]) == "error", "Round end should not advance without executing the round")

func test_simultaneous_attacks() -> void:
    var game = GameState.new()
    make_duel(game)
    var player_id = str(game.state["units"]["player"][0]["id"])
    var enemy_id = str(game.state["units"]["enemy"][0]["id"])
    var events: Array = game.execute_round(
        [order(player_id, "stay", "attack", enemy_id)],
        [order(enemy_id, "stay", "attack", player_id)]
    )
    var state: Dictionary = game.get_state()
    check(int(state["units"]["player"][0]["hp"]) == 35, "Player should take simultaneous damage")
    check(int(state["units"]["enemy"][0]["hp"]) == 35, "Enemy should take simultaneous damage")
    check(int(state["round"]) == 2, "Round should advance")
    check(events.size() >= 3, "Round should emit movement, combat and end events")

func test_defense() -> void:
    var game = GameState.new()
    make_duel(game)
    var player_id = str(game.state["units"]["player"][0]["id"])
    var enemy_id = str(game.state["units"]["enemy"][0]["id"])
    game.execute_round(
        [order(player_id, "stay", "attack", enemy_id)],
        [order(enemy_id, "stay", "defend")]
    )
    check(int(game.state["units"]["player"][0]["hp"]) == 40, "Defending unit should not be attacked by itself")
    check(int(game.state["units"]["enemy"][0]["hp"]) == 40, "Defense should block incoming attack damage")

func test_range_and_target() -> void:
    var game = GameState.new()
    game.start_battle(["artillery"], ["heavy_infantry"], [Vector2i(0, 0)], [Vector2i(5, 0)])
    var enemy: Dictionary = game.state["units"]["enemy"][0]
    enemy["x"] = 3
    enemy["y"] = 0
    var player_id = str(game.state["units"]["player"][0]["id"])
    var enemy_id = str(enemy["id"])
    game.use_commander_ability("player", "recon")
    game.execute_round(
        [order(player_id, "stay", "attack", enemy_id)],
        [order(enemy_id, "stay", "remove_wreck")]
    )
    enemy = game.get_unit_by_id(game.state["units"]["enemy"], enemy_id)
    check(int(enemy["hp"]) == 46, "Artillery should use range 3 and subtract target defense")

    var targets_game = GameState.new()
    targets_game.start_battle(
        ["medium_vehicle"],
        ["light_infantry", "heavy_infantry"],
        [Vector2i(1, 1)],
        [Vector2i(5, 1), Vector2i(5, 2)]
    )
    var first_enemy: Dictionary = targets_game.state["units"]["enemy"][0]
    var second_enemy: Dictionary = targets_game.state["units"]["enemy"][1]
    first_enemy["x"] = 2
    first_enemy["y"] = 1
    second_enemy["x"] = 1
    second_enemy["y"] = 2
    var attacker_id = str(targets_game.state["units"]["player"][0]["id"])
    targets_game.execute_round(
        [order(attacker_id, "stay", "attack", str(second_enemy["id"]))],
        [order(str(first_enemy["id"]), "stay", "remove_wreck"), order(str(second_enemy["id"]), "stay", "remove_wreck")]
    )
    first_enemy = targets_game.get_unit_by_id(targets_game.state["units"]["enemy"], str(first_enemy["id"]))
    second_enemy = targets_game.get_unit_by_id(targets_game.state["units"]["enemy"], str(second_enemy["id"]))
    check(int(first_enemy["hp"]) == 40, "Attack should hit only the selected target")
    check(int(second_enemy["hp"]) == 46, "Selected target should receive weapon damage minus defense")

func test_movement_speed_and_collision() -> void:
    var game = GameState.new()
    game.start_battle(["light_infantry"], ["heavy_infantry"], [Vector2i(0, 0)], [Vector2i(6, 6)])
    var player_id = str(game.state["units"]["player"][0]["id"])
    var enemy_id = str(game.state["units"]["enemy"][0]["id"])
    check(game.get_movement_targets(game.state["units"]["player"][0]).has(Vector2i(2, 0)), "Movement targets should include cells within speed")
    game.execute_round([order(player_id, "right", "defend")], [order(enemy_id, "stay", "defend")])
    check(game.position_of(game.state["units"]["player"][0]) == Vector2i(2, 0), "Light infantry should move two cells")

    var collision_game = GameState.new()
    collision_game.start_battle(["heavy_infantry"], ["heavy_infantry"], [Vector2i(1, 1)], [Vector2i(5, 1)])
    var first: Dictionary = collision_game.state["units"]["player"][0]
    var second: Dictionary = collision_game.state["units"]["enemy"][0]
    second["x"] = 2
    second["y"] = 1
    collision_game.execute_round(
        [order(str(first["id"]), "right", "defend")],
        [order(str(second["id"]), "left", "defend")]
    )
    check(collision_game.position_of(first) == Vector2i(1, 1), "Blocked movement should keep player in place")
    check(collision_game.position_of(second) == Vector2i(2, 1), "Blocked movement should keep enemy in place")

func test_click_movement_target() -> void:
    var game = GameState.new()
    game.start_battle(["light_infantry"], ["heavy_infantry"], [Vector2i(0, 0)], [Vector2i(6, 6)])
    var player_id = str(game.state["units"]["player"][0]["id"])
    var enemy_id = str(game.state["units"]["enemy"][0]["id"])
    var click_order = order(player_id, "right", "defend")
    click_order["move_to"] = Vector2i(1, 0)
    game.execute_round([click_order], [order(enemy_id, "stay", "defend")])
    check(game.position_of(game.state["units"]["player"][0]) == Vector2i(1, 0), "Click movement should stop at the selected cell")

func test_crush() -> void:
    var game = GameState.new()
    game.start_battle(["medium_vehicle"], ["light_infantry"], [Vector2i(1, 1)], [Vector2i(5, 1)])
    var vehicle: Dictionary = game.state["units"]["player"][0]
    var infantry: Dictionary = game.state["units"]["enemy"][0]
    infantry["x"] = 2
    infantry["y"] = 1
    game.execute_round(
        [order(str(vehicle["id"]), "right", "defend")],
        [order(str(infantry["id"]), "stay", "defend")]
    )
    vehicle = game.get_unit_by_id(game.state["units"]["player"], str(vehicle["id"]))
    infantry = game.get_unit_by_id(game.state["units"]["enemy"], str(infantry["id"]))
    check(game.position_of(vehicle) == game.position_of(infantry), "Heavy vehicle should be able to enter a lighter unit cell")
    check(int(infantry["hp"]) == 30, "Crush damage should be mass minus target defense")

func test_infantry_fighters() -> void:
    var game = GameState.new()
    make_duel(game)
    var infantry: Dictionary = game.state["units"]["player"][0]
    infantry["hp"] = 20
    check(game.alive_fighters(infantry) == 2, "Half health should leave half of the fighters")
    check(is_equal_approx(game.firepower_ratio(infantry), 0.5), "Firepower should scale with living fighters")

func test_heavy_wreck() -> void:
    var game = GameState.new()
    game.start_battle(["heavy_vehicle"], ["light_infantry"], [Vector2i(0, 0)], [Vector2i(6, 6)])
    game.state["units"]["player"][0]["hp"] = 0
    game.execute_round([], [])
    check(game.state["units"]["player"].is_empty(), "Destroyed heavy vehicle should leave the active units")
    check(game.state["wrecks"].size() == 1, "Destroyed heavy vehicle should leave a wreck")
    check(game.state["winner"] == "enemy", "Eliminating the last unit should end the battle")

func test_fog_and_recon() -> void:
    var game = GameState.new()
    game.start_battle(["light_infantry"], ["heavy_vehicle"], [Vector2i(0, 0)], [Vector2i(6, 6)])
    check(game.get_visible_units("player").is_empty(), "Distant enemy should be hidden by fog")
    var enemy: Dictionary = game.state["units"]["enemy"][0]
    enemy["x"] = 3
    enemy["y"] = 0
    check(game.get_visible_units("player").size() == 1, "Enemy in vision range should be visible")
    enemy["x"] = 6
    enemy["y"] = 6
    var result: Dictionary = game.use_commander_ability("player", "recon")
    check(str(result["type"]) == "commander", "Recon should be accepted")
    check(game.get_visible_units("player").size() == 1, "Recon should reveal distant enemies")

func test_hidden_target() -> void:
    var game = GameState.new()
    game.start_battle(["artillery"], ["heavy_infantry"], [Vector2i(0, 0)], [Vector2i(5, 0)])
    var enemy: Dictionary = game.state["units"]["enemy"][0]
    enemy["x"] = 3
    enemy["y"] = 0
    var player_id = str(game.state["units"]["player"][0]["id"])
    var enemy_id = str(enemy["id"])
    game.execute_round(
        [order(player_id, "stay", "attack", enemy_id)],
        [order(enemy_id, "stay", "remove_wreck")]
    )
    enemy = game.get_unit_by_id(game.state["units"]["enemy"], enemy_id)
    check(int(enemy["hp"]) == 60, "A hidden target should not be attackable")

func test_reinforcement_delay() -> void:
    var game = GameState.new()
    game.start_battle(["light_infantry"], ["heavy_infantry"], [Vector2i(0, 0)], [Vector2i(6, 6)])
    game.use_commander_ability("player", "reinforcement")
    check(game.state["units"]["player"].size() == 1, "Reinforcement should not spawn immediately")
    game.execute_round([], [])
    check(game.state["units"]["player"].size() == 1, "Reinforcement should wait one round")
    game.execute_round([], [])
    check(game.state["units"]["player"].size() == 2, "Reinforcement should spawn next round")
    check(game.state["pending_abilities"].is_empty(), "Executed ability should leave the queue")

func test_airstrike_delay() -> void:
    var game = GameState.new()
    game.start_battle(["light_infantry"], ["light_infantry"], [Vector2i(0, 0)], [Vector2i(5, 0)])
    var enemy: Dictionary = game.state["units"]["enemy"][0]
    enemy["x"] = 2
    enemy["y"] = 0
    var target_id = str(enemy["id"])
    var result: Dictionary = game.use_commander_ability("player", "airstrike", target_id)
    check(str(result["type"]) == "commander", "Visible airstrike target should be accepted")
    game.execute_round([], [])
    enemy = game.get_unit_by_id(game.state["units"]["enemy"], target_id)
    check(int(enemy["hp"]) == 40, "Airstrike should not hit immediately")
    game.execute_round([], [])
    enemy = game.get_unit_by_id(game.state["units"]["enemy"], target_id)
    check(int(enemy["hp"]) == 20, "Airstrike should hit next round")

func make_duel(game) -> void:
    game.start_battle(["light_infantry"], ["light_infantry"], [Vector2i(1, 1)], [Vector2i(5, 1)])
    var enemy: Dictionary = game.state["units"]["enemy"][0]
    enemy["x"] = 2
    enemy["y"] = 1

func order(unit_id: String, move: String = "stay", action: String = "attack", target_id: String = "") -> Dictionary:
    return {"unit_id": unit_id, "move": move, "action": action, "target_id": target_id, "weapon_id": ""}

func check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error(message)
