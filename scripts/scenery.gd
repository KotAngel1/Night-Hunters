extends Node3D
const Land=preload("res://scripts/land.gd")
var sim
var camera=Camera3D.new()
var key_light=DirectionalLight3D.new()
var mats={}
var models={}
var terrain={}
var sectors={}
var current_cell=Vector2i(-200,-200)
var last_pos=Vector2(1e5,1e5)
var reflection=SubViewport.new()
var mirror_lens=Camera3D.new()
var reflected_at=-1.
var quality=0
var far_dist=152.
var sky_mat=ShaderMaterial.new()
var lake_mat=ShaderMaterial.new()
var lamp_quads=[]
var pieces=[]
var falling=[]
var sparks=[]
var debris=[]
var ground_objs=Node3D.new()
var fire_visuals=[]
var camera_at=Vector2.ZERO
var sun_angle=0.0
var init_draw=true
var fires=[]
var frame_env={}

func setup(s):
	sim=s
	var sh=load("res://shaders/world.gdshader")
	for tag in [0,1,2,3,4,5,6,7,8,10]:
		var mat=ShaderMaterial.new()
		mat.shader=sh
		mat.set_shader_parameter("kind",tag)
		mat.set_shader_parameter("bough",load("res://assets/spruce.png"))
		mats[tag]=mat
	sky_mat.shader=load("res://shaders/frost_sky.gdshader")
	lake_mat.shader=load("res://shaders/lake.gdshader")
	var ridge=load("res://assets/ridge.png")
	for mat in [sky_mat,lake_mat]:mat.set_shader_parameter("ridge",ridge)
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky_mat
	env.sky.radiance_size=Sky.RADIANCE_SIZE_32
	env.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	var atmosphere=WorldEnvironment.new()
	atmosphere.environment=env
	add_child(atmosphere)
	key_light.shadow_enabled=true
	key_light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key_light.directional_shadow_max_distance=62.
	key_light.shadow_bias=0.048
	key_light.shadow_normal_bias=1.15
	add_child(key_light)
	add_child(camera)
	camera.current=true
	camera.fov=58.6
	camera.near=0.024
	camera.far=215
	var water=MeshInstance3D.new()
	water.mesh=PlaneMesh.new()
	water.mesh.size=Vector2(96,68)
	water.layers=2
	water.material_override=lake_mat
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position=Land.pos(Land.LAKE,0.009)
	add_child(water)
	reflection.name="LakeMirror"
	reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
	reflection.size=Vector2i(640,360)
	reflection.gui_disable_input=true
	add_child(reflection)
	mirror_lens.cull_mask=1
	mirror_lens.near=.04
	mirror_lens.far=195.
	reflection.add_child(mirror_lens)
	mirror_lens.current=true
	lake_mat.set_shader_parameter("reflected",reflection.get_texture())
	add_child(ground_objs)
	static_props()
	s.tree_fell.connect(tree_down)
	s.strike.connect(chips)
	s.changed.connect(rebuild_props)
	set_quality(0)
	rebuild_props()

func update_mirror(t):
	var edge=Land.edge(camera_at)
	var in_front=Land.face(-camera.rotation.y).dot((Land.LAKE-camera_at).normalized())
	var render=quality!=2 and edge<56 and (in_front>-.29 or edge<3.)
	lake_mat.set_shader_parameter("mirror_ready",render)
	if not render:
		reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
		reflected_at=-1.
		return
	if absf(t-reflected_at)<.034 and not is_equal_approx(t,reflected_at):return
	reflected_at=t
	var aspect=get_viewport().get_visible_rect().size.aspect()
	var w=896 if quality==1 else 512
	var res=Vector2i(w,maxi(1,roundi(w/maxf(.25,aspect))))
	if res!=reflection.size:reflection.size=res
	mirror_lens.fov=camera.fov
	mirror_lens.position=camera.position
	mirror_lens.position.y=.018-camera.position.y
	mirror_lens.rotation=Vector3(-camera.rotation.x,camera.rotation.y,0)
	reflection.render_target_update_mode=SubViewport.UPDATE_ONCE

func set_quality(v):
	quality=v
	far_dist=[152.,183.,111.][quality]
	key_light.directional_shadow_max_distance=[62.,83.,36.][quality]
	key_light.shadow_enabled=v!=2
	for m in mats.values():m.set_shader_parameter("fog_far",far_dist-3.)
	last_pos=Vector2(1e5,1e5)
	for key in sectors:sectors[key].node.queue_free()
	sectors.clear()

func model(key):
	if not models.has(key):models[key]=load("res://assets/models/"+key+".res")
	return models[key]

func obj(id,parent,at=Vector3.ZERO,kind=0):
	var v=MeshInstance3D.new()
	v.mesh=model(id)
	if kind==10:v.layers=2
	v.name=id
	v.position=at
	v.material_override=mats[kind]
	v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind==10 else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(v)
	return v

func tile(key,detail):
	var n=Node3D.new()
	var groups={}
	for record in sim.cells[key]:
		var is_tree=record.k=="tree"
		if record.k=="grass" and detail>0:continue
		if record.k=="rock" and detail==2:continue
		var id=record.k+str(record.v)
		if is_tree:
			id=["tree","mid","far"][detail]+str(record.v)
			if sim.cut.has(record.id):id="stump"
		if not groups.has(id):groups[id]=[]
		var turn=fposmod(float(record.id)*2.399963,TAU)
		var rot=Basis(Vector3.UP,turn)
		groups[id].append(Transform3D(rot.scaled(Vector3.ONE*record.s),Land.pos(record.p,record.y)))
	for id in groups:
		var ts=groups[id]
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=model(id)
		mm.instance_count=ts.size()
		for j in ts.size():mm.set_instance_transform(j,ts[j])
		var draw=MultiMeshInstance3D.new()
		draw.multimesh=mm
		draw.material_override=mats[4 if id.begins_with("rock") else (3 if id.begins_with("grass") else 2)]
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if detail<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(draw)
	add_child(n)
	sectors[key]={"node":n,"level":detail}

func refresh(at):
	if at.distance_squared_to(last_pos)<25:return
	last_pos=at
	var near_cells={}
	var base=Land.cell(at)
	var r=ceili((far_dist+22.)/32)
	for i in range(base.x-r,base.x+r+1):
		for j in range(base.y-r,base.y+r+1):
			var k=Vector2i(i,j)
			if not sim.cells.has(k):continue
			var d=at.distance_to(Vector2(i*32+16,j*32+16))
			if d>far_dist+23:continue
			near_cells[k]=true
			var detail=0 if d<[43,54,33][quality] else (1 if d<[87,103,63][quality] else 2)
			if sectors.has(k):
				if sectors[k].level==detail:continue
				sectors[k].node.queue_free()
			tile(k,detail)
	for k in sectors.keys():
		if not near_cells.has(k):
			sectors[k].node.queue_free()
			sectors.erase(k)
	var wanted={}
	for i in range(-8,8):
		for j in range(-8,8):
			if Vector2(i*64+32,j*64+32).distance_to(at)>far_dist+47:continue
			var k=Vector2i(i,j)
			wanted[k]=true
			if terrain.has(k):continue
			var node=MeshInstance3D.new()
			node.mesh=load("res://assets/land/%d_%d.res"%[i,j])
			node.material_override=mats[1]
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			terrain[k]=node
	for k in terrain.keys():
		if not wanted.has(k):
			terrain[k].queue_free()
			terrain.erase(k)

func static_props():
	obj("cavern",self,Land.pos(Land.SOUTH,7),5)
	obj("mineMesh",self,Land.pos(Land.MINE,7),5)
	for v in sim.veins:obj("oreBase",self,Land.pos(v.p,v.y),5)
	obj("supplyBox",self,Land.pos(Land.CACHE,7.08),5)
	obj("supplyLid",self,Land.pos(Land.CACHE,7.845),5)
	for record in sim.world.lair:
		var q=Vector2(record[0],record[1])
		var m=obj("bonePile",self,Land.pos(q,Land.height(q)),7)
		m.rotation.y=-record[2]
		m.scale=Vector3.ONE*record[3]
	for i in 2:
		for j in 4:
			var quad=glow_quad(self,true)
			quad.position=lamp_pos(i,j)
			quad.scale=Vector3.ONE*2.7
			quad.material_override.set_shader_parameter("power",0.76)
			lamp_quads.append(quad)

func lamp_pos(index,j):
	var l=sim.world.lamps[j]
	var q=Land.SOUTH+Vector2(l[0],l[2]) if index==0 else Land.MINE-Vector2(l[0],l[2])
	return Land.pos(q,7.26+l[1])

func glow_quad(parent,halo):
	var n=MeshInstance3D.new()
	n.mesh=QuadMesh.new()
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=ShaderMaterial.new()
	mat.shader=load("res://shaders/flame.gdshader")
	mat.set_shader_parameter("halo",halo)
	n.material_override=mat
	parent.add_child(n)
	return n

func rebuild_props():
	for child in ground_objs.get_children():child.queue_free()
	for v in sim.veins:
		if not sim.depleted(v):
			obj({"ore":"oreCrystal","iron":"ironCrystal","copper":"copperCrystal"}[v.k],ground_objs,Land.pos(v.p,v.y),6)
	var root=Land.pos(Land.CACHE,7.08)
	if sim.chest.ranger:obj("stashedBow",ground_objs,root+Vector3.UP*1.18,5)
	if sim.chest.knife:obj("stashedKnife",ground_objs,root+Vector3(0.42,1.16,0.24),5)
	if sim.chest.arrows:
		for i in 3:obj("quiverArrow",ground_objs,root+Vector3(-0.56+0.095*i,1.1,-0.27),5)
	for d in sim.drops:
		var id="drop_"+d.id
		if not ResourceLoader.exists("res://assets/models/"+id+".res"):id="satchel"
		obj(id,ground_objs,Land.pos(d.p,Land.height(d.p)+0.058),7)
	fire_visuals.clear()
	for f in sim.fires:
		var base=Land.pos(f.p,Land.height(f.p))
		obj("embers" if f.life>0 else "logs",ground_objs,base,7)
		if f.life<=0:continue
		var flame=glow_quad(ground_objs,false)
		var glow=glow_quad(ground_objs,true)
		var sparks_root=Node3D.new()
		sparks_root.position=base
		ground_objs.add_child(sparks_root)
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color(1.,0.62,0.14)
		var flecks=[]
		for j in 13:
			var s=MeshInstance3D.new()
			s.mesh=BoxMesh.new()
			s.mesh.size=Vector3(0.012,0.023,0.012)
			s.material_override=mat
			s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sparks_root.add_child(s)
			flecks.append(s)
		var smoke=glow_quad(ground_objs,false)
		smoke.material_override.shader=load("res://shaders/vapor.gdshader")
		smoke.layers=2
		fire_visuals.append([f,base,flame,glow,flecks,smoke])

func tree_down(o,yaw):
	var k=Land.cell(o.p)
	if sectors.has(k):
		var lod=sectors[k].level
		sectors[k].node.queue_free()
		tile(k,lod)
	var pine=obj("tree"+str(o.v),self,Land.pos(o.p,o.y),2)
	pine.rotation.y=fposmod(float(o.id)*2.399963,TAU)
	pine.scale=Vector3.ONE*o.s
	falling.append([pine,sim.clock,Vector3(cos(yaw),0,sin(yaw)),o.y,pine.quaternion])

func chips(o):
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("daaa73") if o.k=="tree" else Color("f5c549") if o.k=="ore" else Color("8ba3b1")
	for i in 11:
		var m=MeshInstance3D.new()
		m.mesh=BoxMesh.new()
		m.mesh.size=Vector3(0.035,0.045,0.062)
		m.material_override=mat
		add_child(m)
		m.position=Land.pos(o.p-Land.face(sim.yaw)*o.r,o.y+(0.85 if o.k=="tree" else 0.53))
		pieces.append([m,sim.clock,m.position,Vector3(randf_range(-2,2),randf_range(1,3.8),randf_range(-2,2))])

func gfx(t):
	for f in falling.duplicate():
		if not f[0].visible:continue
		var k=(t-f[1])/0.92
		if k>1.0:
			f[0].queue_free()
			falling.erase(f)
		else:
			f[0].quaternion=Quaternion(f[2],-k*k*1.61)*f[4]
			f[0].position.y=f[3]-1.2*pow(k,8)
	for part in pieces.duplicate():
		if not part[0].visible:continue
		var age=t-part[1]
		if age>0.61:
			part[0].queue_free()
			pieces.erase(part)
		else:
			part[0].position=part[2]+age*part[3]-4.905*age*age*Vector3.UP
			part[0].rotation=Vector3(age*5,age*8,0)
	var strengths=[]
	for row in fire_visuals:
		var f=row[0]
		var r=row[1]
		var power=(0.18+0.82*smoothstep(0,46,f.life))*(0.94+0.052*sin(t*12+f.p.x)+0.051*sin(t*16.36+f.p.y))
		strengths.append([camera_at.distance_squared_to(f.p),Vector4(r.x,r.y+0.54,r.z,power)])
		for j in [2,3]:
			var n=row[j]
			n.position=r+Vector3.UP*(0.13+0.41*power)
			n.rotation=camera.rotation
			n.scale=Vector3(1.13,0.99*power,1) if j==2 else Vector3.ONE*2.42
			n.material_override.set_shader_parameter("power",power*(1.9 if j==2 else 1.))
			n.material_override.set_shader_parameter("time_s",t)
		var smoke=row[5]
		smoke.rotation=camera.rotation
		smoke.position=r+Vector3(.128,1.08+.31*power,.04)
		smoke.scale=Vector3(1.59,2.38,1.)
		smoke.material_override.set_shader_parameter("time_s",t)
		smoke.material_override.set_shader_parameter("power",power)
		for j in row[4].size():
			var u=fposmod(t*(0.57+0.042*(j%9))+j*0.381,1.)
			row[4][j].position=Vector3(0.24*sin(j*7+u*5)+u*0.19,0.29+u*power*1.35,0.22*cos(j*13+2*u))
			row[4][j].scale=Vector3.ONE*maxf(0.01,(1-u)*power)
	for lamp in lamp_quads:lamp.rotation=camera.rotation
	strengths.sort_custom(func(a,b):return a[0]<b[0])
	var a=strengths[0][1] if strengths.size()>0 else Vector4.ZERO
	var b=strengths[1][1] if strengths.size()>1 else Vector4.ZERO
	for mat in mats.values():
		mat.set_shader_parameter("fire_a",a)
		mat.set_shader_parameter("fire_b",b)

func lighting(e,t):
	var h=e.hour
	var night_hour=h if h<12 else h-24
	var az=(12.-h)*0.213+0.063
	var ma=0.187-night_hour*0.34
	var el=0.177+0.113*cos((h-12.)*0.215)-0.025*(1.-e.daylight)
	var me=0.305-0.015*night_hour*night_hour
	var sun=Land.pos(Land.face(az)*cos(el),sin(el))
	var moon=Land.pos(Land.face(ma)*cos(me),sin(me))
	var primary=sun if e.daylight>0.25 else moon
	primary.y=0.62
	key_light.look_at(-primary,Vector3.UP)
	for mat in mats.values()+[sky_mat,lake_mat]:
		mat.set_shader_parameter("daylight",e.daylight)
		mat.set_shader_parameter("seconds",t)
		mat.set_shader_parameter("hour",h)
		mat.set_shader_parameter("sun_vector",sun)
		mat.set_shader_parameter("moon_vector",moon)
	for mat in [mats[5],mats[6],mats[8],mats[10]]:
		for i in 4:mat.set_shader_parameter("lamp_"+str(i),lamp_pos(int(camera_at.y>250),i))

