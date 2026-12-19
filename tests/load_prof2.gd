extends Node3D
## From pressing "play alone" in the start menu to the first frame of the city.
##   godot --path . res://tests/load_prof2.tscn

func _ready() -> void:
	var s := GDScript.new()
	s.source_code = """extends Node
func _ready():
	await get_tree().create_timer(2.5).timeout
	var t := Time.get_ticks_msec()
	get_tree().current_scene._solo()
	while Game.player == null or not is_instance_valid(Game.player):
		await get_tree().process_frame
	var t1 := Time.get_ticks_msec()
	await get_tree().process_frame
	await get_tree().process_frame
	print('[prof] play -> world built %d ms, -> first frames drawn %d ms' % [t1 - t, Time.get_ticks_msec() - t])
	get_tree().quit()
"""
	s.reload()
	var n := Node.new()
	n.set_script(s)
	get_tree().root.add_child.call_deferred(n)
	get_tree().change_scene_to_file.call_deferred("res://menu.tscn")
