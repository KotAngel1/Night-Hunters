extends SceneTree
# Explicit developer action. Never run during import or a regular game.
const Land=preload("res://scripts/land.gd")
var substrate=Land.new()
func _initialize():
	if not "--rebuild-land" in OS.get_cmdline_user_args():
		print("To replace all terrain resources run godot --headless --script tools/rebuild_land.gd -- --rebuild-land")
		quit()
		return
	for i in range(-8,8):
		for j in range(-8,8):
			build_ground(i,j)
	print("256 landscape patches saved.")
	quit()
func build_ground(ix,iz):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N=48
	for i in N+1:
		for j in N+1:
			var p=Vector2(ix*64.0+i*64.0/N,iz*64.0+j*64.0/N)
			var h=Land.height(p)
			var normal=Vector3(h-Land.height(p+Vector2(0.35,0)),0.35,Land.height(p+Vector2(0,0.35))-h).normalized()
			var ao=1.0
			for ob in substrate.around(p,3.8):
				var r=ob.s*(1.9 if ob.k=="tree" else 1.49)
				var d=p.distance_to(ob.p)
				ao=minf(ao,.52+.48*smoothstep(r*.088,r+.25,d))
			st.set_color(Color(ao,1.,1.))
			st.set_normal(normal)
			st.add_vertex(Land.pos(p,h))
	for i in N:
		for j in N:
			var a=i*(N+1)+j
			for k in [a,a+1,a+N+1,a+1,a+N+2,a+N+1]:
				st.add_index(k)
	var m=st.commit()
	var result=ResourceSaver.save(m,"res://assets/land/%d_%d.res"%[ix,iz],ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
