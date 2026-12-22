extends Node3D
const Session=preload("res://scripts/survival.gd")
const View=preload("res://scripts/view.gd")
const Interface=preload("res://scripts/interface.gd")
const Sound=preload("res://scripts/sound.gd")
var sim
var view
var ui
var audio
var mode="menu"
var previous="menu"
var has_save=false
var started=false
var holding=false
var spinning=false
var next_hud=0.
var next_save=5.
var current_action=["","","",null]
var config={"volume":0.72,"forest":.85,"fauna":.91,"actions":.86,"music":.30,"sense":1.0,"audio":true,"quality":0,"fps":false,"fullscreen":false}
var demo
var demo_id=0
var demo_time=0.
var demo_howl=0.
var demo_snarl=0.
var save_error=false
var storage_path=Session.FILE
var preferences_path="user://settings_011.cfg"
var pending_gender="male"
var appearance_only=false
var quitting=false

func _ready():
	get_tree().auto_accept_quit=false
	DisplayServer.window_set_title("Стылое озеро   •   Night Hunters   /   Godot 0.11")
	DisplayServer.window_set_min_size(Vector2i(850,510))
	Engine.max_fps=120
	read_options()
	sim=Session.new()
	sim.start()
	has_save=sim.load_run(storage_path)
	if storage_path==Session.FILE and not has_save and not FileAccess.file_exists(storage_path) and not FileAccess.file_exists(storage_path+".bak"):
		for slot in ["010","09","08"]:
			var path="user://expedition_"+slot+".save"
			if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"):
				has_save=sim.load_run(path)
				break
	if sim.death!="":has_save=false
	audio=Sound.new()
	add_child(audio)
	audio.build()
	view=View.new()
	add_child(view)
	view.open_view(sim)
	sim.sound.connect(audio.play)
	var layer=CanvasLayer.new()
	add_child(layer)
	ui=Interface.new()
	layer.add_child(ui)
	ui.setup(self)
	apply_options()
	show_screen("menu")

func show_screen(target):
	if demo!=null and target!=mode:stop_demo()
	if target in ["help","settings","confirm","gallery"]:previous="menu" if not started else "pause"
	mode=target
	if mode=="play":
		if sim.death!="":mode="dead"
		else:started=true
	holding=false
	spinning=false
	if mode=="bag":
		audio.play("bag")
		ui.preview_3d=ui.bag_3d
		ui.selection=sim.hand
		ui.update_doll()
	if mode=="gallery":show_demo(0)
	elif mode=="menu":show_demo(4)
	elif mode!="play" and started and mode!="dead":save()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if mode=="play" else Input.MOUSE_MODE_VISIBLE
	ui.set_portrait_mode(mode)
	ui.targets.clear()
	ui.pointer=Vector2(-1,-1)
	if demo==null:
		view.draw_frame(mode=="character")
		current_action=sim.action()
	ui.queue_redraw()
	audio.mix_scene(demo if demo!=null else sim,not mode in ["gallery","play","menu"],mode)

func choose_character(edit=false):
	appearance_only=edit
	pending_gender=sim.gender
	previous="bag" if edit else ("dead" if mode=="dead" else ("pause" if started else "menu"))
	ui.preview_3d=false
	ui.spin=0.16
	show_screen("character")

func start_fresh():
	if demo!=null:stop_demo()
	view.free()
	sim=Session.new()
	sim.start()
	sim.gender=pending_gender
	sim.sound.connect(audio.play)
	view=View.new()
	add_child(view)
	view.open_view(sim)
	view.set_quality(config.quality)
	next_save=5.
	started=true
	show_screen("play")
	save()

func save():
	if not started or sim==null:return
	var ok=sim.save_run(storage_path)
	has_save=ok and sim.death==""
	save_error=not ok
	if not ok:sim.say("Не удалось записать сохранение",4)
	next_save=5.

func stop_game():
	if quitting:return
	quitting=true
	save()
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	for a in audio.get_children():
		a.stop()
	# Allow the audio server to finish the last buffer before unloading the scene.
	await get_tree().create_timer(0.30).timeout
	get_tree().quit()

func _notification(what):
	if not is_node_ready():return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		stop_game()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if mode=="play":show_screen("pause")
		AudioServer.set_bus_mute(0,true)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:AudioServer.set_bus_mute(0,false)

func read_options():
	var settings=ConfigFile.new()
	if settings.load(preferences_path)!=OK:
		if preferences_path!="user://settings_011.cfg":return
		if settings.load("user://settings_010.cfg")!=OK and settings.load("user://settings_09.cfg")!=OK:return
	for k in config:
		var v=settings.get_value("display",k,config[k])
		if typeof(v)==typeof(config[k]):config[k]=v
	config.sense=clampf(config.sense,0.3,2.5)
	for key in ["volume","actions","forest","fauna","music"]:config[key]=clampf(config[key],0,1)
	config.quality=clampi(config.quality,0,2)

func apply_options():
	var settings=ConfigFile.new()
	for k in config:settings.set_value("display",k,config[k])
	settings.save(preferences_path)
	audio.enabled=config.audio
	audio.level=config.volume
	audio.levels(config.forest,config.fauna,config.actions,config.music)
	if view.quality!=config.quality:view.set_quality(config.quality)
	get_viewport().msaa_3d=[Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_DISABLED][config.quality]
	get_viewport().scaling_3d_scale=[1.,1.,0.76][config.quality]
	if DisplayServer.get_name()!="headless":
		var desired=DisplayServer.WINDOW_MODE_FULLSCREEN if config.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode()!=desired:DisplayServer.window_set_mode(desired)
	ui.queue_redraw()

func button(cmd):
	if cmd=="":return
	audio.play("ui")
	if "/" in cmd:
		var fields=cmd.split("/")
		var id=fields[1]
		if fields[0]=="demo":show_demo(int(id))
		elif mode=="character" and fields[0]=="gender" and id in ["male","female"]:
			pending_gender=id
		elif mode=="bag":
			match fields[0]:
				"slot":
					ui.selection=id
					if sim.tool(id):sim.equip(id)
				"use":
					if id=="skin":sim.sip()
					elif id=="meat":sim.eat()
					elif id=="raw":sim.cook()
					else:sim.equip(id)
				"drop":sim.drop_item(id)
				"make":
					if sim.craft(id)=="" and sim.count(id):ui.selection=id
			ui.update_doll()
			if sim.dirty:save()
		ui.queue_redraw()
		return
	match cmd:
		"new":
			if has_save or started:show_screen("confirm")
			else:choose_character()
		"begin":choose_character()
		"appearance":
			if mode=="bag":choose_character(true)
		"toggle_3d":
			ui.preview_3d=not ui.preview_3d
			if mode=="bag":ui.bag_3d=ui.preview_3d
			ui.set_portrait_mode(mode)
		"accept_gender":
			if mode!="character":return
			if appearance_only:
				sim.gender=pending_gender
				sim.dirty=true
				sim.say("Облик изменён")
				show_screen("bag")
			else:start_fresh()
		"resume":show_screen("play")
		"back":show_screen(previous)
		"gallery","help","settings":show_screen(cmd)
		"exit":stop_game()
		"clear_marker":
			sim.marker=null
			save()
		"volume+","volume-","forest+","forest-","fauna+","fauna-","actions+","actions-","music+","music-":
			var key=cmd.left(-1)
			config[key]=clampf(config[key]+(0.1 if cmd.ends_with("+") else -0.1),0,1)
		"sense+","sense-":config.sense=clampf(config.sense+(0.1 if cmd.ends_with("+") else -0.1),0.3,2.5)
		"audio","fps","fullscreen":config[cmd]=not config[cmd]
		"quality":config.quality=(config.quality+1)%3
	if cmd in ["volume+","volume-","forest+","forest-","fauna+","fauna-","actions+","actions-","music+","music-","sense+","sense-","audio","fps","quality","fullscreen"]:apply_options()
	ui.queue_redraw()

func _input(event):
	if ui==null:return
	if event is InputEventMouseMotion:
		if mode=="play" and not sim.lit_timer:
			sim.yaw=wrapf(sim.yaw+event.screen_relative.x*0.0023*config.sense,-PI,PI)
			sim.pitch=clampf(sim.pitch-event.screen_relative.y*0.0023*config.sense,-1.36,1.32)
		elif mode!="play":
			ui.pointer=event.position
			if mode in ["bag","character"] and spinning:
				if not ui.preview_3d:
					ui.preview_3d=true
					if mode=="bag":ui.bag_3d=true
					ui.set_portrait_mode(mode)
				ui.spin+=event.relative.x*0.016
				ui.update_doll()
			ui.queue_redraw()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:
			holding=false
			spinning=false
		elif mode=="play":
			holding=true
			sim.use_hand()
		else:
			var at=event.position
			if mode=="bag" and ui.turn_area.has_point(at) and ui.hit(at)=="":spinning=true
			elif mode=="character" and ui.hit(at).begins_with("gender/"):
				button(ui.hit(at))
				spinning=ui.preview_3d
			elif mode=="map" and ui.map_area.has_point(at):
				var q=((at-ui.map_area.position)/ui.map_area.size-Vector2(0.5,0.5))*Vector2(1000,-1000)
				sim.marker=null if sim.marker!=null and q.distance_to(sim.marker)<32 else q
				save()
				ui.queue_redraw()
			else:button(ui.hit(at))
		return
	if not event is InputEventKey or event.echo:return
	var key=event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if not event.pressed:
		if key==KEY_1:holding=false
		return
	if key==KEY_F11:button("fullscreen")
	elif key==KEY_F3:button("fps")
	elif key==KEY_ESCAPE or key==KEY_P:
		if mode=="play":show_screen("pause")
		elif mode in ["map","pause","bag"]:show_screen("play")
		elif mode in ["gallery","settings","help","confirm","character"]:show_screen(previous)
	elif mode=="character":
		if key in [KEY_LEFT,KEY_1,KEY_A]:button("gender/male")
		elif key in [KEY_RIGHT,KEY_2,KEY_D]:button("gender/female")
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:button("accept_gender")
		elif key==KEY_V:button("toggle_3d")
	elif mode=="menu" and key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		button("resume" if has_save else "new")
	elif mode=="gallery":
		if key==KEY_LEFT:show_demo(posmod(demo_id-1,10))
		if key==KEY_RIGHT:show_demo((demo_id+1)%10)
		if key>=KEY_1 and key<=KEY_9:show_demo(key-KEY_1)
		if key==KEY_0:show_demo(9)
	elif mode in ["bag","map","play"]:
		if key==KEY_TAB or key==KEY_I:show_screen("play" if mode=="bag" else "bag")
		elif key==KEY_M:show_screen("play" if mode=="map" else "map")
		elif key==KEY_H:show_screen("help")
		elif mode=="play" and sim.death=="" and sim.lit_timer<=0:
			match key:
				KEY_E:sim.interact()
				KEY_F:sim.wood_fire()
				KEY_R:sim.pickup()
				KEY_G:sim.face_cave()
				KEY_Q:sim.sip()
				KEY_SPACE:
					if sim.jump<=0:sim.jump_speed=4.62
				KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
					if key==KEY_1 and sim.hand=="axe":
						holding=true
						sim.use_hand()
					else:sim.quick(key-KEY_1+1)

func _physics_process(dt):
	if mode!="play":return
	var axis=Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_W))-int(Input.is_physical_key_pressed(KEY_S)))
	if not sim.lit_timer:
		sim.yaw+=(int(Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_LEFT)))*dt*1.83
		sim.pitch=clampf(sim.pitch+(int(Input.is_key_pressed(KEY_UP))-int(Input.is_key_pressed(KEY_DOWN)))*dt*1.31,-1.36,1.32)
	sim.tick(dt,axis,Input.is_key_pressed(KEY_SHIFT),holding)
	next_save-=dt
	if sim.death!="":
		save()
		show_screen("dead")
	elif next_save<=0 or (sim.dirty and next_save<4.6):save()

func _process(dt):
	if ui==null:return
	if mode=="play":
		view.draw_frame()
		next_hud-=dt
		if next_hud<=0:
			current_action=sim.action()
			next_hud=0.055
			ui.queue_redraw()
	elif mode in ["bag","character"]:
		if mode=="bag":sim.message_time-=dt
		ui.queue_redraw()
	elif demo!=null:animate_demo(dt)
	audio.mix_scene(demo if demo!=null else sim,not mode in ["gallery","play","menu"],mode)

# Preview data never references the live player's inventory, clock or predator list.
func show_demo(index):
	if index<0 or index>=10:return
	audio.reset_space()
	demo_id=index
	demo_time=0.
	demo_howl=0.64
	demo_snarl=4.83
	if demo==null:
		demo=Session.new()
		# The gallery has an independent clock. Pause any short-lived effects in the live world.
		for lists in [view.falling,view.pieces]:
			for fx in lists:fx[0].visible=false
	for r in view.actors.values():r.root.queue_free()
	view.actors.clear()
	demo.actors.clear()
	demo.fires.clear()
	var cam=[[0.1,6.55,0,-0.092],[0.,13.43,-1.12,0.071],[0.,12.25,0.134,0.137],[0.,1.3,-0.05,-0.185],[0.,4.91,0.,-.133],[0.,4.52,0.,-.16],[.73,1.3,-.88,.18],[.16,6.74,0.,-.147],[5.3,12.85,.06,-.164],[.35,-56.6,-2.91,-.153]][index]
	view.camera.fov=[54.,58.,58.,52.,39.,37.,62.,35.,63.,65.][index]
	demo.p=Vector2(cam[0],cam[1])
	demo.yaw=cam[2]
	demo.pitch=cam[3]
	demo.env=demo.climate(fposmod([0,19.1,0,22.94,15.3,10.6,14.,8.17,16.75,11.3][index]-11.,24)*50)
	if index==0:
		for o in [[-0.83,9.41,2.38,"close"],[1.25,10.18,-2.61,"stalk"],[-2.7,11.98,1.57,"seek"]]:
			var w=demo.new_animal("wolf",Vector2(o[0],o[1]),o[2])
			w.mode=o[3]
	elif index==3:demo.fires.append({"p":Vector2(-0.43,4.35),"life":165.,"used":true})
	elif index in [4,5,7]:
		var place=Vector2(.16,9.42) if index==4 else (Vector2(.26,9.28) if index==5 else Vector2(.16,9.66))
		var w=demo.new_animal({4:"deer",5:"bear",7:"wolf"}[index],place,-2.14)
		w.mode="walk"
	view.sim=demo
	view.rebuild_props()
	view.last_pos=Vector2(1e4,1e4)
	animate_demo(0.)
	ui.queue_redraw()

func animate_demo(dt):
	demo_time+=dt
	demo.clock=demo_time+2.35
	if demo_id==0:
		var w=demo.actors[2]
		var phase=demo_time*0.49-1.11
		w.p=Vector2(2.41*sin(phase),12.53+0.68*cos(phase))
		w.speed=1.18
		w.stride=demo_time*4.29+1.64*sin(phase*2)
		w.yaw=atan2(2.41*cos(phase),-0.68*sin(phase))
		demo.actors[0].yaw=2.38+0.112*sin(demo_time*1.17)
		demo.actors[1].yaw=-2.61+0.28*sin(0.86*demo_time)
		if demo_time>=demo_howl:
			audio.play("howl",demo.actors[0].p)
			demo_howl=demo_time+10.2
		if demo_time>=demo_snarl:
			audio.play("growl",demo.actors[1].p)
			demo_snarl=demo_time+6.
	elif demo_id in [4,5,7]:
		var w=demo.actors[0]
		var phase=demo_time*.43
		w.yaw=-2.185+.285*sin(phase*.83)
		w.mode="rest" if demo_id==4 and fmod(demo_time,11.)>5. else "walk"
		demo.yaw=-.145+.034*sin(phase*.37) if mode=="menu" else .042+.026*sin(phase*.41)
		if mode=="gallery" and demo_time>demo_howl:
			audio.play({4:"call",5:"roar",7:"growl"}[demo_id],w.p)
			demo_howl=demo_time+12.
	elif demo_id==6:
		demo.yaw=-.95+.42*sin(demo_time*.22)
		if demo_time>=demo_howl:
			audio.play("bough",demo.p+Vector2(-4,3))
			demo_howl=demo_time+7.
	elif demo_id==8:
		demo.yaw=.06+.20*sin(demo_time*.22)
	elif demo_id==9:
		demo.yaw=-2.91+.21*sin(demo_time*.19)
	demo.jump=[-.77,-.01,-.1,-.4,-.54,-.84,-.077,-1.09,-.48,-.065][demo_id]
	view.draw_frame(true)

func stop_demo():
	for r in view.actors.values():r.root.queue_free()
	view.actors.clear()
	view.camera.fov=58.6
	view.sim=sim
	for lists in [view.falling,view.pieces]:
		for fx in lists:fx[0].visible=true
	view.next_refresh=0.
	view.last_pos=Vector2(1e4,1e4)
	view.rebuild_props()
	audio.reset_space()
	demo=null

