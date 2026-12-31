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
    scene._on_battle_execute_pressed()
    await process_frame
    if int(scene.game_state.get_state()["round"]) < 2:
        push_error("UI smoke test could not execute a round")
        quit(1)
        return
    print("Godot UI smoke test passed")
    quit(0)
