extends SceneTree
func _initialize():
	call_deferred("exercise")

func exercise():
	var g=load("res://Main.tscn").instantiate()
	g.preferences_path="user://nh_08_launch.cfg"
	g.storage_path="user://nh_08_launch.save"
	root.add_child(g)
	await process_frame
	await process_frame
	var exit_button=false
	for item in g.ui.targets:
		if item[1]=="exit":exit_button=true
	if not exit_button or g.mode!="menu" or g.demo_id!=4:
		printerr("Startup menu failed")
		quit(1)
		return
	if FileAccess.file_exists(g.preferences_path):DirAccess.remove_absolute(g.preferences_path)
	print("NH MENU OK - normal exit")
	g.button("exit")
