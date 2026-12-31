extends SceneTree

func _init() -> void:
    call_deferred("_run")

func _run() -> void:
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene._on_new_game_pressed()
    scene._on_add_unit_pressed()
    scene._on_squad_continue_pressed()
    scene._on_deployment_cell_pressed(8)
    scene._on_deployment_start_pressed()
    await process_frame
    if scene.screen != "battle" or scene.game_state == null:
        push_error("UI smoke test could not start a battle")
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
