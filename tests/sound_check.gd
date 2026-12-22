extends SceneTree
# Test both the native project and the exported resource pack.
var total=0
var bad=0
var cues=[]
const SLOT="user://nh_010_audio_test.save"
const PREF="user://nh_010_audio_test.cfg"
func check(ok,title):
	total+=1
	if not ok:
		bad+=1
		printerr("FAIL  ",title)
func clear_slots():
	for file in [SLOT,SLOT+".bak",PREF]:
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)
func _initialize():
	call_deferred("exercise")
func exercise():
	clear_slots()
	var g=load("res://Main.tscn").instantiate()
	g.storage_path=SLOT
	g.preferences_path=PREF
	root.add_child(g)
	await process_frame
	await process_frame
	var a=g.audio
	var m=AudioServer.get_bus_index("NH_Music")
	check(a.music.playing and a.music.stream.loop and a.music.stream.get_length()>=299.95,"score")
	check(is_equal_approx(g.config.music,.30) and a.music.bus=="NH_Music","defaults")
	for channel in ["Master","NH_Fauna","NH_Action","NH_Forest","NH_Music"]:
		check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(channel))==0,"dry "+channel)
	var raw=[a.clips.step[0],a.loops.flames.stream,a.clips.howl[0],a.clips.hit[0]]
	var hz=[44100,44100,8000,48000]
	var raw_bytes=[52096,3398588,44360,454912]
	for i in 4:
		var w=raw[i]
		check(w is AudioStreamWAV and w.format==AudioStreamWAV.FORMAT_16_BITS and w.data.size()==raw_bytes[i] and w.mix_rate==hz[i],"WAV parameters "+str(i))
		var hash_ctx=HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		hash_ctx.update(w.data)
		check(hash_ctx.finish().hex_encode()==["9230017677ee6960a5f2c4698156bf8c18888242e218cd2d6a96586f677d9dc8", "21b4d31f147c7be3b8b5f31da82e43b61595ed5c9931b8b18c9400a4b7d0c281", "ea503a5010d7ae3f66f598b03f0a2c9989ca7c4dc0db1e34b524d0bd75260195", "29d681d1e694cad09606dd0edb5ee267046b0953b9888d66004e8fd349f3dd34"][i],"PCM identity "+str(i))
	g.button("settings")
	await process_frame
	for i in 3:g.button("music-")
	check(AudioServer.is_bus_mute(m) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("NH_Action")),"mute music only")
	g.button("music+")
	var cfg=ConfigFile.new()
	check(not AudioServer.is_bus_mute(m) and cfg.load(PREF)==OK and is_equal_approx(cfg.get_value("display","music"),.1),"persist music level")
	g.button("audio")
	check(AudioServer.is_bus_mute(m) and AudioServer.is_bus_mute(AudioServer.get_bus_index("NH_Action")),"mute all")
	g.button("audio")
	g.button("back")
	g.button("gallery")
	g.show_demo(3)
	await create_timer(.76).timeout
	check(a.values.flames>.30 and a.loops.flames.stream.loop_end==849647,"campfire")
	a.loops.flames.seek(19.09)
	a.music.seek(299.79)
	await create_timer(.70).timeout
	check(a.music.playing and a.music.get_playback_position()<2.,"music loop")
	check(a.loops.flames.playing and a.loops.flames.get_playback_position()<2.,"fire loop")
	g.show_demo(8)
	await create_timer(.86).timeout
	check(a.values.lake>.38 and a.values.flames<.1,"shore")
	g.show_demo(9)
	await create_timer(.95).timeout
	check(a.indoors and a.values.lake<.075 and a.values.hollow>.46,"cave")
	check(a.route("step")=="NH_Action" and a.route("hit")=="NH_Action" and a.route("howl")=="NH_Fauna","no processed route")
	g.button("back")
	g.button("begin")
	g.button("accept_gender")
	g.set_physics_process(false)
	var s=g.sim
	s.sound.connect(func(id,_p):cues.append(id))
	s.actors.clear()
	s.p=Vector2.ZERO
	a.mix_scene(s,false)
	for i in 50:s.move(.01,Vector2(0,-1),false)
	check("step" in cues and a.last.has("step"),"snow movement")
	s.p=Vector2(0,-58.5)
	a.mix_scene(s,false)
	s.cue("step")
	check(a.last.has("stonefoot"),"rock movement")
	s.p=Vector2.ZERO
	a.mix_scene(s,false)
	s.env=s.climate(630.)
	s.spawn_pack()
	check("howl" in cues and a.last.has("howl"),"pack arrival")
	var speaker=a.emitters[posmod(a.index-1,a.emitters.size())]
	check(speaker.stream==raw[2] and is_equal_approx(speaker.pitch_scale,1.) and is_zero_approx(speaker.attenuation_filter_db),"howl original")
	s.hurt(s.actors[0],1.)
	check("hit" in cues and a.last.has("hit"),"damage")
	var matched=false
	for node in a.emitters:
		if node.stream==raw[3] and node.pitch_scale==1. and node.attenuation_filter_db==0.:matched=true
	check(matched,"no hit processing")
	await create_timer(.8).timeout
	check(a.score_gain<.14,"music ducks")
	g.queue_free()
	await process_frame
	await create_timer(.37).timeout
	clear_slots()
	print("NH AUDIO ",total-bad,"/",total)
	quit(1 if bad else 0)
