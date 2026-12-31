extends SceneTree

func _init() -> void:
    call_deferred("_run")

func _run() -> void:
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene._on_new_game_pressed()
    scene._on_faction_selected(1)
    if scene.current_faction != "ashen":
        push_error("UI smoke test could not select second faction")
        quit(1)
        return
    scene._on_add_unit_pressed()
    scene._on_squad_continue_pressed()
    scene._on_deployment_cell_pressed(8)
    scene._on_deployment_start_pressed()
    await process_frame
    if scene.screen != "battle" or scene.game_state == null:
        push_error("UI smoke test could not start a battle")
        quit(1)
        return
    var state: Dictionary = scene.game_state.get_state()
    if str(state["factions"]["player"]) != "ashen" or str(state["factions"]["enemy"]) != "steel":
        push_error("UI smoke test did not create different faction armies")
        quit(1)
        return
    for panel_id in scene.battle_panels:
        scene.battle_panel_toggles[panel_id].button_pressed = false
        if scene.battle_panels[panel_id].visible:
            push_error("UI smoke test could not hide panel: %s" % panel_id)
            quit(1)
            return
    scene._on_show_all_panels()
    for panel_id in scene.battle_panels:
        if not scene.battle_panels[panel_id].visible:
            push_error("UI smoke test could not restore panel: %s" % panel_id)
            quit(1)
            return
    scene.selected_commander = "recon"
    scene._on_battle_ability_pressed()
    scene._on_battle_phase_pressed()
    if str(scene.game_state.get_state()["phase"]) != "maneuver":
        push_error("UI smoke test could not enter maneuver phase")
        quit(1)
        return
    scene._on_battle_cell_pressed(9)
    var selected_order: Dictionary = scene.player_orders[scene.selected_unit_id]
    if str(selected_order["move"]) != "right":
        push_error("UI smoke test could not set movement by cell click")
        quit(1)
        return
    scene._on_battle_phase_pressed()
    if str(scene.game_state.get_state()["phase"]) != "attack":
        push_error("UI smoke test could not enter attack phase")
        quit(1)
        return
    var enemy_unit: Dictionary = scene.game_state.get_state()["units"]["enemy"][0]
    var enemy_index = int(enemy_unit["y"]) * 7 + int(enemy_unit["x"])
    scene._on_battle_cell_pressed(enemy_index)
    selected_order = scene.player_orders[scene.selected_unit_id]
    if str(selected_order["action"]) != "attack" or str(selected_order["target_id"]) != str(enemy_unit["id"]):
        push_error("UI smoke test could not set attack target by unit click")
        quit(1)
        return
    scene._on_battle_phase_pressed()
    if str(scene.game_state.get_state()["phase"]) != "round_end" or scene.battle_execute_button.disabled:
        push_error("UI smoke test could not enter round end phase")
        quit(1)
        return
    scene._on_battle_execute_pressed()
    await process_frame
    if int(scene.game_state.get_state()["round"]) < 2 or str(scene.game_state.get_state()["phase"]) != "commander":
        push_error("UI smoke test could not execute a round and return to commander phase")
        quit(1)
        return
    print("Godot UI smoke test passed")
    quit(0)
