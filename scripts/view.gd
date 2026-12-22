extends "res://scripts/scenery.gd"
var actors={}
var projectiles=[]
var held=Node3D.new()
var held_name=""
var outfit=""
var nocked=null
var next_arrow_check=0.
var next_refresh=0.0
var last_glow=0.0

func open_view(session):
	setup(session)
	camera.add_child(held)
	draw_frame()

func tool_view(t):
	if held_name!=sim.hand or outfit!=sim.gender:
		for c in held.get_children():c.queue_free()
		held_name=sim.hand
		outfit=sim.gender
		nocked=null
		var suffix="_"+outfit
		if sim.is_bow():
			obj(sim.hand,held,Vector3.ZERO,10)
			var grip=obj("archerGrip"+suffix,held,Vector3.ZERO,10)
			grip.scale=Vector3(-0.94,0.94,0.94)
			# Keep the rear end of the arrow on the string of the chosen bow.
			var string_z=0.244 if sim.hand=="bow" else 0.186
			nocked=obj("handArrow",held,Vector3.ZERO,10)
			next_arrow_check=0.
			nocked.rotation=Vector3(.013,-atan2(.034,string_z),0.)
			nocked.position=Vector3(0,.134,string_z)-nocked.basis*Vector3(0,0,.336)
		else:obj("hand_"+held_name+suffix,held,Vector3.ZERO,10)
	var phase=sim.stats.distance*3.59
	var rest=0.83 if sim.lit_timer>0 else 0.
	var swing=sin(PI*sim.swing/0.57)
	var hit=pow(maxf(0,swing),3.)
	var ratio=get_viewport().get_visible_rect().size.aspect()
	var offset=Vector3(0.015*sim.walk*sin(phase),0.012*sim.walk*sin(phase*2)+0.004*sin(t*1.9)-rest*0.23,0)
	var factor=0.172
	if sim.is_bow():
		var recoil=0.075*sin(PI*sim.shot_cd/0.72)
		held.position=(Vector3(-0.185,-0.174-recoil,-0.703+recoil)+offset)*factor
		held.rotation=Vector3(0,0,-0.245+recoil)
		held.scale=Vector3.ONE*factor*0.89
		nocked.visible=(sim.count("arrows")+sim.count("barrows"))>0 and sim.shot_cd<0.52
		if nocked.visible and t>=next_arrow_check:
			next_arrow_check=t+.055
			var bone=sim.count("barrows")>0 and (not sim.count("arrows") or sim.bone_for_shot(sim.target()))
			nocked.mesh=model("boneArrow" if bone else "handArrow")
	else:
		var hand_x=minf(ratio,1.98)*0.219-0.022-0.33*hit
		held.position=(Vector3(hand_x,-0.265+swing*0.08-0.135*hit,-0.625)+offset)*factor
		held.rotation=Vector3(-0.395-hit*0.924+0.2*swing,0.49-hit*0.44,-0.257+0.08*swing+hit*0.3)
		held.scale=Vector3.ONE*factor*clampf(ratio*0.64,0.42,0.865)

var rigs={}
func rig(w):
	var n=Node3D.new()
	n.name="Wild_"+str(w.id)
	add_child(n)
	var sk=Skeleton3D.new()
	n.add_child(sk)
	var skin=Skin.new()
	if not rigs.has(w.species):
		rigs[w.species]=JSON.parse_string(FileAccess.get_file_as_string("res://assets/"+w.species+"_skeleton.json"))
	var rest=[]
	for row in rigs[w.species]:
		var parent=int(row[1])
		var at=Vector3(row[2],row[3],row[4])
		var i=sk.add_bone(row[0])
		if parent>=0:sk.set_bone_parent(i,parent)
		sk.set_bone_rest(i,Transform3D(Basis.IDENTITY,at-rest[parent] if parent>=0 else at))
		rest.append(at)
		skin.add_bind(i,Transform3D(Basis.IDENTITY,-at))
	sk.reset_bone_poses()
	var body=MeshInstance3D.new()
	body.skeleton=NodePath("..")
	body.skin=skin
	body.material_override=mats[8]
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	sk.add_child(body)
	return {"root":n,"skeleton":sk,"body":body,"lod":-1,"last":-1000.}

func pose(a,w,t,dist):
	var wolf=w.species=="wolf"
	var deer=w.species=="deer"
	var bear=w.species=="bear"
	var alive=w.hp>0
	var lod=int(dist>([30.,46.,20.][quality]))
	if lod!=a.lod:
		a.body.mesh=model("wild_"+w.species+("_lod" if lod else ""))
		a.lod=lod
		a.last=-1000.
	var placing=Land.pos(w.p,Land.height(w.p)+.006)
	var side=Land.face(w.yaw)
	var rise=Land.height(w.p+side*.44)-Land.height(w.p-side*.44)
	var incline=clampf(atan2(rise,.88),-.415,.415)
	a.root.rotation=Vector3(incline,-w.yaw,0. if alive else PI*.5)
	if not alive:
		var center=.93 if bear else (.66 if wolf else 1.03)
		placing+=Vector3.UP*(.40 if bear else (.166 if wolf else .233))-a.root.basis*Vector3(0,center,0)
	a.root.position=placing
	if lod and absf(t-a.last)<.08 and alive:return
	a.last=t
	var sk=a.skeleton
	var power=smoothstep(.04,1.31,w.speed) if alive else 0.
	var run=smoothstep(2.85,5.55,w.speed)
	var pace=w.stride*lerpf(1.,.72,run)
	var tick=t*(2.5 if bear else 3.1)+float(w.id)*2.46
	var breath=sin(tick)*.009 if alive else 0.
	var hunting=wolf and w.mode=="stalk"
	var attack=0.
	if alive:
		if bear and w.mode=="swipe":attack=smoothstep(1.11,1.45,w.cd)
		if wolf and w.mode=="attack":attack=smoothstep(.83,1.15,w.cd)
	var bob=power*(.019+run*.033)*cos(pace*2.)
	var drop=.079 if hunting else 0.
	sk.set_bone_pose_position(0,Vector3(0.,breath+bob-drop-.054*attack,-attack*.072))
	var nod=-.043+breath*2.7+.047*power*sin(pace*2.-.54)
	var glance=.087*sin(tick*.47)
	if deer and w.mode=="rest":
		nod-=1.21*pow(.5+.5*cos(.74*t+float(w.id)*3.1),5.)
	elif wolf:
		if hunting or w.mode in ["attack","close"]:
			glance=clampf(angle_difference(-w.yaw,-Land.angle_to(camera_at-w.p)),-.62,.62)
			nod+=.113-.26*attack
		elif w.mode=="seek":nod-=.37+.145*sin(tick)
	elif bear:nod-=.065+.107*sin(tick*.43)+.24*attack
	if not alive:
		nod=-.42
		glance=.12
	sk.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(nod*.72,glance*.4,breath)))
	sk.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(nod*.28-incline*.32,glance*.6,breath*1.77)))
	sk.set_bone_pose_rotation(3,Quaternion.from_euler(Vector3(power*.28,.14*sin(tick*1.6)+.19*power*sin(pace),0.)) if alive else Quaternion.IDENTITY)
	for j in 4:
		var aft=j>=2
		var b=4+j*4
		var step=pace+PI*int((j==1) or (j==2))
		if run>.01:step=lerpf(step,pace+(.69 if j%2 else 0.)+(PI if aft else 0.),run)
		var lift=maxf(0.,cos(step)) *power
		var reach=sin(step)*power*(.255+run*.40)*(.81 if bear else 1.)
		var fold=lift*(.41+.36*run)+drop*1.85
		var upper=reach+fold*(-.60 if aft else .49)
		var knee=fold*(1.09 if aft else -1.03)
		var hock=fold*(-.70 if aft else .58)
		if not alive:
			upper=.22 if aft else -.25
			knee=.89 if aft else -.83
			hock=-.5 if aft else .53
		if bear and j==1:upper+=attack*.93
		sk.set_bone_pose_rotation(b,Quaternion(Vector3.RIGHT,upper))
		sk.set_bone_pose_rotation(b+1,Quaternion(Vector3.RIGHT,knee))
		sk.set_bone_pose_rotation(b+2,Quaternion(Vector3.RIGHT,hock))
		sk.set_bone_pose_rotation(b+3,Quaternion(Vector3.RIGHT,-upper-knee-hock-.32*lift-incline*.63))

func update_fauna(t):
	var seen={}
	for w in sim.actors:
		var dist=camera_at.distance_to(w.p)
		if w.harvested or dist>(120 if w.species=="bear" else 85):continue
		if not actors.has(w.id):actors[w.id]=rig(w)
		var a=actors[w.id]
		seen[w.id]=true
		pose(a,w,t,dist)
	for id in actors.keys():
		if not seen.has(id):
			actors[id].root.queue_free()
			actors.erase(id)


func draw_frame(preview=false):
	var t=sim.clock
	camera_at=sim.p
	frame_env=sim.env
	camera.position=Land.pos(sim.p,sim.eye()+0.025*sim.walk*sin(sim.stats.distance*7.18))
	camera.rotation=Vector3(sim.pitch+sim.shaking*0.06*sin(t*53)+maxf(0,20-sim.hero.heat)*0.0003*sin(t*34),-sim.yaw-sim.shaking*0.06*cos(t*33),0.)
	held.visible=not preview
	if not preview:tool_view(t)
	refresh(camera_at)
	update_mirror(t)
	lighting(frame_env,t)
	update_fauna(t)
	if t>next_refresh:
		next_refresh=t+0.66
		for v in sim.veins:
			if sim.cooldown.has(v.id) and not sim.depleted(v):
				sim.cooldown.erase(v.id)
				rebuild_props()
	gfx(t)
	while projectiles.size()<sim.arrows.size():projectiles.append(obj("handArrow",self))
	while projectiles.size()>sim.arrows.size():projectiles.pop_back().queue_free()
	for j in sim.arrows.size():
		var arrow=sim.arrows[j]
		projectiles[j].mesh=model("boneArrow" if arrow.get("bone",false) else "handArrow")
		projectiles[j].position=Land.pos(arrow.p,arrow.y)
		projectiles[j].rotation=Vector3(atan2(arrow.vy,arrow.v.length()),-Land.angle_to(arrow.v),0)

