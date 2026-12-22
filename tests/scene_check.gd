extends SceneTree
const Session=preload("res://scripts/survival.gd")
const View=preload("res://scripts/view.gd")
func _initialize():
	call_deferred("run")
func run():
	var sim=Session.new()
	sim.start()
	var view=View.new()
	root.add_child(view)
	view.open_view(sim)
	for m in [view.sky_mat,view.lake_mat,view.mats[1],view.lamp_quads[0].material_override]:
		print(m.shader.resource_path," ",m.shader.get_shader_uniform_list().size()," uniforms")
	print(view.terrain.size()," chunks and ",view.sectors.size()," groups loaded")
	for key in ["axe","steel","knife","heavy","ranger","pick","bow"]:
		sim.hand=key
		view.draw_frame()
		await process_frame
	for gender in ["male","female"]:
		sim.gender=gender
		for id in ["bow","ranger"]:
			sim.hand=id
			sim.pack.arrows=1
			view.draw_frame()
			await process_frame
			var b=view.nocked
			var nock=b.transform*Vector3(0,0,.336)
			var dir=b.basis*Vector3.FORWARD
			var pass_at=nock-dir*(nock.z/dir.z)
			var z=.244 if id=="bow" else .186
			if not b.visible or absf(nock.z-z)>.0001 or absf(nock.x)>.0001 or pass_at.y<.116 or absf(pass_at.x-.034)>.001:
				printerr("FAIL arrow shelf ",id,gender)
				quit(1)
				return
			sim.pack.erase("arrows")
			view.draw_frame()
			if b.visible:
				quit(1)
				return
	print("NH ARROW BOTH BOWS OK")
	sim.hand="axe"
	sim.update_pack({"wood":6})
	sim.wood_fire()
	sim.interact()
	for i in 80:sim.tick(0.025)
	view.draw_frame()
	await process_frame
	sim.clock=650
	sim.env=sim.climate(650)
	sim.spawn_pack()
	for p in [Vector2(0,0),Vector2(0,-54),Vector2(91,405),Vector2(90,438),Vector2(499,-499),Vector2.ZERO]:
		sim.p=p
		for i in 3:
			sim.tick(0.025)
			view.draw_frame()
			await process_frame
	print("Scene cycle OK")
	view.queue_free()
	await process_frame
	quit()
