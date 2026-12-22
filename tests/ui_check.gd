extends SceneTree
# End-to-end test of the actual main scene. Keep test data isolated.
const SAVE="user://ui_test_08.save"
const SETTINGS="user://ui_test_08.cfg"
var g
var count=0
var bad=0

func check(passed,msg):
	count+=1
	if not passed:
		bad+=1
		printerr("FAIL  ",msg)

func clear_files():
	for file in [SAVE,SAVE+".bak",SAVE+".tmp",SETTINGS]:
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)

func boot():
	g=load("res://Main.tscn").instantiate()
	g.storage_path=SAVE
	g.preferences_path=SETTINGS
	root.add_child(g)

func key(k):
	var event=InputEventKey.new()
	event.physical_keycode=k
	event.pressed=true
	g._input(event)
	event.pressed=false
	g._input(event)

func click(p):
	var e=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)

func press(cmd):
	for item in g.ui.targets:
		if item[1]==cmd:
			click(item[0].get_center())
			return
	check(false,"Missing button in "+g.mode+" > "+cmd)
	g.button(cmd)

func frames():
	await process_frame
	await process_frame

func _initialize():
	call_deferred("exercise")

func exercise():
	clear_files()
	boot()
	await frames()
	check(g.mode=="menu" and not g.has_save,"fresh menu")
	press("new")
	await frames()
	check(g.mode=="character" and not g.started and not g.has_save,"character before creating a save")
	check(g.ui.character_cards.size()==2 and g.ui.icons.has_all(g.sim.rules.items.keys()),"two choices and full inventory atlas")
	for id in g.sim.rules.items:
		var icon=g.ui.icons[id]
		check(icon is AtlasTexture and icon.region.has_area() and Rect2(Vector2.ZERO,icon.atlas.get_size()).encloses(icon.region),"sprite "+id)
	press("gender/female")
	await frames()
	check(g.pending_gender=="female" and g.sim.gender=="male","choice stays pending")
	key(KEY_ESCAPE)
	await frames()
	check(g.mode=="menu" and not g.has_save and not FileAccess.file_exists(SAVE),"cancel leaves no new run")
	press("new")
	await frames()
	key(KEY_RIGHT)
	key(KEY_V)
	await frames()
	check(g.pending_gender=="female" and g.ui.preview_3d,"keyboard preview")
	for sex in ["male","female"]:
		var body=g.ui.dolls[sex].get_child(0)
		check(body.mesh.resource_name=="hunter_"+sex and body.material_override.get_shader_parameter("cloth")!=null,"costume "+sex)
		check(body.mesh.get_aabb().size.y>1.65 and body.mesh.surface_get_array_index_len(0)>100000,"3D model "+sex)
	press("accept_gender")
	await frames()
	check(g.started and g.mode=="play" and g.has_save and g.sim.gender=="female","new game")
	check(g.sim.pack=={"axe":1,"meat":4,"matches":1} and g.sim.capacity==10,"unchanged starting equipment")
	check(g.view.outfit=="female","woman first-person arms")
	key(KEY_TAB)
	await frames()
	check(g.mode=="bag" and g.ui.turn_area.has_area(),"open pack")
	var old_clock=g.sim.clock
	var old_items=g.sim.pack.duplicate()
	press("appearance")
	await frames()
	press("gender/male")
	await frames()
	press("accept_gender")
	await frames()
	check(g.mode=="bag" and g.sim.gender=="male" and g.view.outfit=="male","swap to man in expedition")
	press("appearance")
	await frames()
	key(KEY_2)
	key(KEY_ENTER)
	await frames()
	check(g.sim.gender=="female" and g.sim.pack==old_items and g.sim.clock==old_clock,"appearance preserves progress")
	if not g.ui.preview_3d:
		press("toggle_3d")
		await frames()
	press("toggle_3d")
	await frames()
	check(not g.ui.preview_3d,"portrait button not blocked by spinning")
	var before=g.ui.spin
	var motion=InputEventMouseMotion.new()
	motion.relative=Vector2(70,0)
	g.spinning=true
	g._input(motion)
	g.spinning=false
	await frames()
	check(g.ui.preview_3d and g.ui.spin!=before,"drag on portrait switches to turntable")
	g.sim.update_pack({"wood":6,"stone":4,"wpelt":4,"hide":4,"bearhide":3})
	await frames()
	press("make/pick")
	await frames()
	check(g.sim.hand=="pick" and g.sim.count("pick")==1,"craft from button")
	press("make/pack20")
	await frames()
	check(g.sim.capacity==20,"pack20")
	press("make/pack40")
	await frames()
	check(g.sim.capacity==40,"pack40")
	press("slot/axe")
	await frames()
	check(g.sim.hand=="axe" and old_clock==g.sim.clock,"equip and pause")
	key(KEY_M)
	await frames()
	check(g.mode=="map" and g.ui.map_area.has_area(),"map")
	click(g.ui.map_area.get_center()+g.ui.map_area.size*Vector2(0.25,-0.125))
	await frames()
	check(g.sim.marker!=null and g.sim.marker.distance_to(Vector2(250,125))<0.01,"map coordinates")
	key(KEY_M)
	await frames()
	check(g.mode=="play","close map")
	key(KEY_ESCAPE)
	await frames()
	press("settings")
	await frames()
	check(g.mode=="settings","settings")
	for bus in ["forest","fauna","actions","music"]:
		var value=g.config[bus]
		press(bus+"-")
		await frames()
		check(is_equal_approx(g.config[bus],value-.1),"mix "+bus)
	press("quality")
	await frames()
	check(g.config.quality==1 and g.view.quality==1,"view option")
	key(KEY_ESCAPE)
	await frames()
	press("help")
	await frames()
	check(g.mode=="help","controls")
	key(KEY_ESCAPE)
	await frames()
	old_clock=g.sim.clock
	press("gallery")
	await frames()
	for i in 10:
		key(KEY_1+i if i<9 else KEY_0)
		await frames()
		check(g.demo_id==i and g.mode=="gallery" and g.view.sim!=g.sim,"demo "+str(i))
	key(KEY_ESCAPE)
	await frames()
	check(g.sim.clock==old_clock and g.view.sim==g.sim and g.demo==null and g.mode=="pause","gallery isolation")
	press("new")
	await frames()
	check(g.mode=="confirm","confirm replacement")
	press("begin")
	await frames()
	check(g.mode=="character" and g.sim.capacity==40,"old run intact on choosing replacement")
	key(KEY_LEFT)
	key(KEY_ESCAPE)
	await frames()
	check(g.mode=="pause" and not g.save_error and g.sim.gender=="female" and FileAccess.file_exists(SAVE+".bak"),"pause and backup")
	g.queue_free()
	await frames()
	boot()
	await frames()
	check(g.mode=="menu" and g.has_save and g.sim.gender=="female" and g.sim.capacity==40 and g.sim.marker!=null and g.config.quality==1,"restore run and options")
	key(KEY_ENTER)
	await frames()
	check(g.mode=="play","resume")
	g.sim.harm(500,"Испытание")
	await create_timer(0.13).timeout
	check(g.mode=="dead" and not g.has_save,"death")
	press("begin")
	await frames()
	check(g.mode=="character","new character after death")
	key(KEY_1)
	key(KEY_ENTER)
	await frames()
	check(g.mode=="play" and g.sim.gender=="male" and g.sim.death=="","fresh male run")
	g.queue_free()
	await frames()
	await create_timer(0.23).timeout
	clear_files()
	print("NH UI ",count-bad,"/",count)
	quit(1 if bad else 0)

