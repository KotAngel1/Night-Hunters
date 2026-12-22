extends SceneTree
# Validate skin bindings, animated poses, asset organization and spatial sound.
const Game=preload("res://Main.tscn")
const Session=preload("res://scripts/survival.gd")
const SAVE="user://nh_09_world.save"
const CFG="user://nh_09_world.cfg"
var total=0
var bad=0
var g

func check(passed,message):
	total+=1
	if not passed:
		bad+=1
		printerr("FAIL  ",message)

func _initialize():
	call_deferred("exercise")

func exercise():
	g=Game.instantiate()
	g.storage_path=SAVE
	g.preferences_path=CFG
	root.add_child(g)
	await process_frame
	await process_frame
	check(g.mode=="menu" and g.demo_id==4 and g.view.sim!=g.sim,"title scene")
	var view=g.view
	var sound=g.audio
	var clips=0
	for pool in sound.clips.values():
		for clip in pool:
			if clip!=null and clip.get_length()>.1:clips+=1
	check(clips==99 and sound.loops.size()==4 and sound.music.stream.get_length()>299.,"104 audio clips")
	for k in ["wind","lake","flames","hollow"]:
		var stream=sound.loops[k].stream
		var repeats=stream.loop_mode==AudioStreamWAV.LOOP_FORWARD if stream is AudioStreamWAV else stream.loop
		check(repeats and stream.get_length()>=15.,"stereo loop "+k)
	var repeated=false
	for k in ["crunch","stonefoot","chop","growl","roar","bough","bird","drip","ice"]:
		var old=null
		for i in 12:
			var clip=sound.choose(k)
			if old==clip:repeated=true
			old=clip
	check(not repeated,"sample rotation")
	var ok=true
	for tag in ["tree","mid","far","rock","grass"]:
		for i in (8 if tag in ["rock","grass"] else 10):
			var mesh=view.model(tag+str(i))
			if mesh==null or mesh.get_surface_count()<1:ok=false
	check(ok,"forest library")
	for id in ["axe","pick","knife","heavy","steel","ranger","bow"]:
		var name=id if id in ["ranger","bow"] else "hand_"+id
		check(view.model(name)!=null and view.model("worn_"+id)!=null and view.model("drop_"+id)!=null,"gear "+id)
	check(view.mirror_lens.cull_mask==1,"mirror mask")
	for id in [4,5,7]:
		g.show_screen("gallery")
		g.show_demo(id)
		var w=g.demo.actors[0]
		var a=view.actors[w.id]
		var sk=a.skeleton
		check(sk.get_bone_count()==20 and a.body.skin.get_bind_count()==20 and a.body.get_node(a.body.skeleton)==sk,"bindings "+w.species)
		var ary=a.body.mesh.surface_get_arrays(0)
		var weights=ary[Mesh.ARRAY_WEIGHTS]
		var ids=ary[Mesh.ARRAY_BONES]
		ok=true
		for i in range(0,weights.size(),4):
			var sum=0.
			for j in 4:
				sum+=weights[i+j]
				if ids[i+j]>=20 or ids[i+j]<0:ok=false
			if absf(sum-1.)>.0002:ok=false
		check(ok,"influences "+w.species)
		w.speed=2.
		w.stride=1.
		view.pose(a,w,2.,4.)
		var rot=sk.get_bone_pose_rotation(4)
		w.stride=4.
		view.pose(a,w,3.,4.)
		check(not sk.get_bone_pose_rotation(4).is_equal_approx(rot),"animated joints "+w.species)
		view.pose(a,w,4.,64.)
		check(a.lod==1 and a.body.mesh.resource_name.ends_with("_lod"),"distance mesh "+w.species)
		await process_frame
	g.button("back")
	g.button("begin")
	g.button("accept_gender")
	var s=g.sim
	var v=g.view
	s.update_pack({"wood":6})
	s.wood_fire()
	s.interact()
	for i in 80:s.tick(.025)
	v.draw_frame()
	check(v.fire_visuals.size()==1 and v.fire_visuals[0].size()==6,"fire smoke")
	s.p=Vector2(0,-59.)
	sound.mix_scene(s,false)
	check(sound.indoors and sound.filters[0].wet>.2,"cave acoustics")
	s.p=Vector2.ZERO
	sound.mix_scene(s,false)
	check(not sound.indoors and sound.filters[0].wet<.05,"outdoor acoustics")
	v.set_quality(2)
	v.draw_frame()
	check(not v.lake_mat.get_shader_parameter("mirror_ready"),"fast mode")
	v.set_quality(1)
	v.draw_frame()
	check(v.lake_mat.get_shader_parameter("mirror_ready"),"lake reflection")
	g.queue_free()
	await process_frame
	await create_timer(.35).timeout
	for file in [SAVE,SAVE+".bak",SAVE+".tmp",CFG]:
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)
	print("NH WORLD ",total-bad,"/",total)
	quit(1 if bad else 0)

