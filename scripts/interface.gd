extends Control
# HUD in logical pixels. Godot scales the entire canvas and input to the window.
const PAPER=Color("f1f5f2")
const MUTED=Color("a7c0ca")
const ORANGE=Color("ffb66c")
const ICE=Color("90d7ec")
const RED=Color("ff8272")
const DEEP=Color("091a27")
const PANEL=Color("0c1e2aef")
const STROKE=Color("7499a757")
const VITALS=["hp","heat","food","water"]
const COLORS=[Color("f57a6b"),Color("83d6ff"),Color("ffc270"),Color("59b2f3")]
const VITAL_NAMES=["Здоровье","Тепло","Сытость","Вода"]
var game
var sim
var mode=""
var title_font=load("res://assets/Oswald.ttf")
var regular=ThemeDB.fallback_font
var emblem=load("res://assets/emblem.svg")
var atlas=load("res://assets/atlas.png")
var icons={}
var targets=[]
var buttons={}
var sw=1440.
var sh=810.
var pointer=Vector2(-1,-1)
var selection="axe"
var recipe_hover=""
var spin=0.08
var portraits={}
var dolls={}
var held_items={}
var active_items={}
var preview_3d=false
var bag_3d=true
var quivers={}
var faces={}
var portrait_fade
const KIT=[
	"axe","pick","heavy","steel","knife","matches",
	"bow","ranger","arrows","barrows","pack20","pack40",
	"meat","raw","skin","wood","stone","sulfur",
	"hide","wpelt","bearhide","bone","iron","copper"
]
# Individual regions keep the blade of the hatchet and the ends of the bows inside the tile.
const KIT_RECTS=[
	[19,9,257,246],[287,15,230,241],[532,12,236,243],[786,11,245,244],[1052,9,219,243],[1297,25,223,220],
	[24,268,226,242],[271,258,234,252],[526,259,231,250],[780,259,241,250],[1044,276,217,226],[1291,264,233,245],
	[12,553,243,193],[264,546,252,203],[532,513,224,248],[772,525,253,228],[1035,541,225,206],[1290,529,236,225],
	[9,777,250,234],[261,781,252,229],[512,778,249,230],[778,774,234,238],[1029,786,245,225],[1285,779,244,230]
]
var turn_area=Rect2()
var character_cards={}
var map_area=Rect2()
var last_toast=""
var atlas_hints=["Озеро","Серная пещера","Метка"]
var veil_tex:GradientTexture2D
var shade_tex:GradientTexture2D
var tint_tex:GradientTexture2D

func fade_texture(a,b,from,to,radial=false):
	var g=Gradient.new()
	g.colors=PackedColorArray([a,b])
	var t=GradientTexture2D.new()
	t.width=512
	t.height=256
	t.gradient=g
	t.fill_from=from
	t.fill_to=to
	if radial:t.fill=GradientTexture2D.FILL_RADIAL
	return t

func setup(parent):
	game=parent
	sim=game.sim
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var kit=load("res://assets/equipment.png")
	for i in KIT.size():
		var coords=KIT_RECTS[i]
		var cell=AtlasTexture.new()
		cell.atlas=kit
		cell.region=Rect2(coords[0],coords[1],coords[2],coords[3])
		cell.filter_clip=true
		icons[KIT[i]]=cell
	var cover=load("res://assets/hunters.png")
	for kind in ["male","female"]:
		var pic=AtlasTexture.new()
		pic.atlas=cover
		pic.region=Rect2(0 if kind=="male" else 768,0,768,1024)
		pic.filter_clip=true
		faces[kind]=pic
	portrait_fade=fade_texture(Color("06101900"),Color("061019fa"),Vector2(0,0),Vector2(0,1))
	for key in ["hp","heat","food","water","fire","bag","map","clock","frost","anvil","rotate","task","close","mouse","sound","mute"]:
		icons["sign_"+key]=load("res://assets/icons/sign_"+key+".svg")
	veil_tex=fade_texture(Color("061423fa"),Color("0614230a"),Vector2(0,0),Vector2(0.7,0))
	shade_tex=fade_texture(Color("03121cd4"),Color("03121c00"),Vector2.ZERO,Vector2(0,1))
	tint_tex=fade_texture(Color("ffffff00"),Color("ffffffff"),Vector2(0.5,0.5),Vector2(1.02,0.84),true)
	for kind in ["male","female"]:make_portrait(kind)
	update_doll()

func make_portrait(kind):
	var portrait=SubViewport.new()
	portrait.name="HunterPreview_"+kind
	portrait.size=Vector2i(520,720)
	portrait.transparent_bg=true
	portrait.own_world_3d=true
	portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED
	portrait.msaa_3d=Viewport.MSAA_4X
	add_child(portrait)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.06 if kind=="male" else 1.96
	cam.position=Vector3(0,0.905 if kind=="male" else .85,3.05)
	portrait.add_child(cam)
	cam.current=true
	var doll=Node3D.new()
	portrait.add_child(doll)
	var mat=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var body=MeshInstance3D.new()
	body.mesh=load("res://assets/models/hunter_"+kind+".res")
	var outfit=ShaderMaterial.new()
	outfit.shader=load("res://shaders/wardrobe.gdshader")
	outfit.set_shader_parameter("cloth",load("res://assets/"+kind+".png"))
	body.material_override=outfit
	doll.add_child(body)
	var held=MeshInstance3D.new()
	held.position=Vector3(.26,.815,-.078) if kind=="female" else Vector3(.284,.896,-.085)
	held.material_override=mat
	held.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	doll.add_child(held)
	var quiver=MeshInstance3D.new()
	quiver.mesh=load("res://assets/models/back_quiver.res")
	quiver.material_override=mat
	quiver.position=Vector3(0,0,.065) if kind=="female" else Vector3(.03,.055,.225)
	doll.add_child(quiver)
	quivers[kind]=quiver
	portraits[kind]=portrait
	dolls[kind]=doll
	held_items[kind]=held
	active_items[kind]=""

func set_portrait_mode(next_mode):
	sim=game.sim
	update_doll()
	for kind in portraits:
		var active=preview_3d and (next_mode=="character" or (next_mode=="bag" and kind==sim.gender))
		portraits[kind].render_target_update_mode=SubViewport.UPDATE_ONCE if active else SubViewport.UPDATE_DISABLED

func update_doll():
	if game==null or game.sim==null:return
	var item="axe" if game.mode=="character" and not game.appearance_only else game.sim.hand
	for kind in portraits:
		quivers[kind].visible=(game.mode!="character" or game.appearance_only) and (game.sim.count("arrows")+game.sim.count("barrows"))>0
		if active_items[kind]!=item:
			active_items[kind]=item
			held_items[kind].mesh=load("res://assets/models/worn_"+item+".res")
		dolls[kind].rotation.y=PI+spin
		dolls[kind].position.y=0.
		if preview_3d and (game.mode=="character" or (game.mode=="bag" and kind==game.sim.gender)):
			portraits[kind].render_target_update_mode=SubViewport.UPDATE_ONCE

func box(rect,fill,border=Color.TRANSPARENT,rad=7):
	var key=[fill,border,rad]
	if not buttons.has(key):
		var style=StyleBoxFlat.new()
		style.bg_color=fill
		style.border_color=border
		style.set_border_width_all(1 if border.a>0 else 0)
		style.set_corner_radius_all(rad)
		buttons[key]=style
	draw_style_box(buttons[key],rect)

func label(text,x,y,px=18,color=PAPER,weight=false,align=0,w=-1,shadow=false):
	var font=title_font if weight else regular
	var strval=str(text)
	if w>0:
		var natural=font.get_string_size(strval,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if natural>w:px=maxi(10,floori(px*w/natural))
	var start=Vector2(x,y)
	if shadow:draw_string_outline(font,start,strval,align,w,px,5,Color("06131c8e"))
	draw_string(font,start,strval,align,w,px,color)

func middle(text,x,y,w,px=18,color=PAPER,bold=false):
	label(text,x,y,px,color,bold,HORIZONTAL_ALIGNMENT_CENTER,w)

func icon(id,x,y,extent,c=Color.WHITE):
	if not icons.has(id):return
	var tex=icons[id]
	var rect=Rect2(x,y,extent,extent)
	if id in KIT:
		var dims=tex.get_size()
		var fit=dims*(extent/maxf(dims.x,dims.y))
		rect=Rect2(rect.get_center()-fit*.5,fit)
		draw_texture_rect(tex,Rect2(rect.position+Vector2(1,2),fit),false,Color(0,0,0,.61*c.a))
	draw_texture_rect(tex,rect,false,c)

func line(x,y,w):
	draw_line(Vector2(x,y),Vector2(x+w,y),STROKE,1.)

func hot(rect,cmd):
	targets.append([rect,cmd])
	return rect.has_point(pointer)

func hit(at):
	for i in range(targets.size()-1,-1,-1):
		if targets[i][0].has_point(at):return targets[i][1]
	return ""

func button(cmd,caption,x,y,w,h=44,primary=false):
	var r=Rect2(x,y,w,h)
	var hover=hot(r,cmd)
	box(r,(Color("ffd098") if hover else ORANGE) if primary else (Color("345365") if hover else Color("19303fe8")),ORANGE if hover else (Color.TRANSPARENT if primary else STROKE),6)
	middle(caption,x+7,y+h*0.5+6,w-14,18,DEEP if primary else PAPER)
	return hover

func _draw():
	if game==null:return
	sw=size.x
	sh=size.y
	sim=game.sim
	mode=game.mode
	targets.clear()
	turn_area=Rect2()
	character_cards.clear()
	map_area=Rect2()
	match mode:
		"play":hud()
		"menu","pause":landing()
		"character":character_select()
		"bag":inventory()
		"map":map_panel()
		"gallery":gallery()
		_:dialog()

func landing():
	var b=(sh-810.)/2.
	draw_texture_rect(veil_tex,Rect2(0,0,sw,sh),false)
	draw_texture_rect(shade_tex,Rect2(0,sh,sw,-180),false)
	var x=84.
	draw_texture_rect(emblem,Rect2(x,b+76,64,64),false)
	label("N I G H T   H U N T E R S",x+82,b+105,20,PAPER,true)
	label("GODOT   /   0.11     •     ТЕСТОВАЯ СБОРКА",x+82,b+130,13,MUTED)
	var paused=mode=="pause"
	label("ПАУЗА" if paused else "СТЫЛОЕ",x-3,b+244,84,PAPER,true)
	if paused:
		label("%s     /     %s     /     %d °C"%[day_clock(sim.env.hour),sim.env.phase,roundi(sim.env.temp)],x,b+289,22,ICE)
		label("В пути   %s      •      %d м"%[elapsed(sim.clock),sim.stats.distance],x,b+329,18,PAPER)
	else:
		label("ОЗЕРО",x-3,b+331,84,PAPER,true)
		draw_line(Vector2(x+228,b+306),Vector2(x+337,b+306),ORANGE,3)
	var top=b+380
	var rows=[]
	if paused or game.has_save:rows.append(["resume","Продолжить поход"])
	rows.append(["new","Новый поход" if game.has_save or paused else "Начать поход"])
	rows.append_array([["gallery","Свет и звук"],["help","Управление"],["settings","Настройки"],["exit","Выйти из игры"]])
	for i in rows.size():
		button(rows[i][0],rows[i][1],x,top+i*55,338,46,i==0)
	label("Одиночная игра     /     1 км²     /     Зимний лес",x,sh-35,15,MUTED)
	label("Стылое озеро" if paused else "Северное побережье",sw-342,sh-51,18,PAPER,true,2,286,true)
	label("ПОХОД НА ПАУЗЕ" if paused else ("СТЫЛОЕ ОЗЕРО    •    ДЕНЬ  %02d"%(1+int((sim.rules.climate.startHour+24.*sim.clock/sim.rules.climate.dayLength)/24.))),sw-342,sh-28,13,Color("cbe4ee"),false,2,286,true)

func day_clock(hour):
	var minutes=floori(hour*60.)
	return "%02d:%02d"%[floori(minutes/60.),minutes%60]

func elapsed(seconds):
	return "%02d:%02d"%[floori(seconds/60.),floori(seconds)%60]

func keycap(key,x,y,w=42):
	box(Rect2(x,y,w,27),Color("e2eff2"),Color.TRANSPARENT,4)
	middle(key,x+2,y+19,w-4,15,DEEP,true)

func hud():
	draw_texture_rect(shade_tex,Rect2(0,0,sw,160),false,Color(1,1,1,0.68))
	draw_texture_rect(shade_tex,Rect2(0,sh,sw,-184),false)
	if sim.hero.heat<26:draw_texture_rect(tint_tex,Rect2(0,0,sw,sh),false,Color(0.53,0.83,1.,0.85*(1.-sim.hero.heat/26)))
	if sim.damage_flash>0:draw_texture_rect(tint_tex,Rect2(0,0,sw,sh),false,Color(1.,0.07,0.025,sim.damage_flash*2.35))
	var place="Стылое озеро"
	if sim.inside(sim.p):place="Серная пещера" if sim.p.y<0 else "Рудник"
	elif sim.p.distance_to(sim.LAIR)<65:place="Медвежье логово"
	elif absf(sim.p.x)>105 or absf(sim.p.y)>146:place="Северная чаща" if sim.p.y>0 else "Волчий бор"
	draw_texture_rect(emblem,Rect2(31,28,58,58),false)
	label(place.to_upper(),102,53,26,PAPER,true,0,276,true)
	label("%d °C   /   %s   /   %s"%[roundi(sim.env.temp),sim.env.phase,day_clock(sim.env.hour)],102,78,17,ICE,false,0,280,true)
	var cx=sw/2.
	var cy=sh/2.
	var deg=rad_to_deg(sim.yaw)
	var compass=["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"]
	for k in range(floori((deg-55)/5),ceili((deg+55)/5)):
		var posx=cx+(k*5-deg)*4.3
		var major=k%9==0
		draw_line(Vector2(posx,31),Vector2(posx,44 if major else 36),PAPER,1.2)
		if major:label(compass[posmod(roundi(k/9.),8)],posx-23,65,17,PAPER,true,1,46,true)
	draw_colored_polygon(PackedVector2Array([Vector2(cx-6,14),Vector2(cx+6,14),Vector2(cx,24)]),ORANGE)
	var marks=[]
	if sim.marker!=null:marks.append([sim.marker,ORANGE,"Цель"])
	var f=sim.nearest_fire(sim.p)
	if f!=null and (f.life>0 or not f.used):marks.append([f.p,Color("ff9856"),"Костёр"])
	for m in marks:
		var delta=rad_to_deg(angle_difference(sim.yaw,sim.angle_to(m[0]-sim.p)))
		if absf(delta)<57 and sim.p.distance_to(m[0])>4:
			var u=cx+delta*4.3
			draw_circle(Vector2(u,42),5.,m[1])
			label("%s  %d м"%[m[2],sim.p.distance_to(m[0])],u-72,89,15,m[1],true,1,144,true)
	var objective=sim.objective()
	box(Rect2(sw-385,28,355,85),Color("091925bc"),STROKE)
	draw_rect(Rect2(sw-385,39,3,62),ORANGE)
	label(objective[0].to_upper(),sw-361,62,20,ORANGE,true,0,307)
	label(objective[1],sw-361,92,17,PAPER,false,0,307)
	if game.config.fps:label("GODOT   •   %d FPS    /    X  %d    Z  %d"%[Engine.get_frames_per_second(),500+sim.p.x,500+sim.p.y],sw-386,143,16,PAPER,true,2,354,true)
	var prompt=game.current_action
	draw_circle(Vector2(cx,cy),4,Color("051423bc"))
	draw_circle(Vector2(cx,cy),2.3,ORANGE if prompt[2]=="shot" else PAPER)
	if sim.hit_flash>0:
		for v in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			draw_line(Vector2(cx,cy)+v*5.,Vector2(cx,cy)+v*10.,ORANGE,2.)
	if prompt[1]!="":
		var w=clampf(regular.get_string_size(prompt[1],0,-1,18).x+118,254,508)
		box(Rect2(cx-w*0.5,cy+54,w,49),PANEL,STROKE)
		if prompt[0]!="":keycap(prompt[0],cx-w*0.5+11,65+cy,52)
		middle(prompt[1],cx-w*0.5+(70 if prompt[0]!="" else 14),cy+85,w-(84 if prompt[0]!="" else 28),18)
		if sim.lit_timer>0:draw_rect(Rect2(cx-w/2.,cy+99,w*(1.-sim.lit_timer/sim.rules.survival.matchTime),4),ORANGE)
	if sim.message_time>0:
		var width=clampf(regular.get_string_size(sim.message,0,-1,18).x+50,190,850)
		box(Rect2(cx-width/2.,sh-191,width,43),PANEL,STROKE)
		middle(sim.message,cx-width/2.+14,sh-163,width-28,18,ORANGE)
	var fire=sim.nearest_fire(sim.p,10,true)
	if fire!=null:
		icon("sign_fire",33,sh-151,24,ORANGE)
		label(("Вы согреваетесь   " if sim.p.distance_to(fire.p)<4.5 else "До огня   %d м   "%sim.p.distance_to(fire.p))+elapsed(fire.life),65,sh-132,18,ORANGE,true,0,-1,true)
	elif sim.hero.heat<25:label("ПЕРЕОХЛАЖДЕНИЕ",35,sh-130,17,RED,true,0,-1,true)
	for j in 4:
		var center=Vector2(67+j*83,sh-80)
		var value=sim.hero[VITALS[j]]
		var c=COLORS[j] if value>22 else RED
		draw_circle(center,34,Color("081725dc"))
		draw_arc(center,30,-PI*0.5,PI*1.5,64,Color("8bafbd3c"),3.5,true)
		draw_arc(center,30,-PI*0.5,-PI*0.5+TAU*value/100.,64,c,3.5,true)
		icon("sign_"+VITALS[j],center.x-10,center.y-21,20,c)
		middle(str(ceili(value)),center.x-24,center.y+19,48,17,PAPER,true)
	box(Rect2(36,sh-30,308,5),Color("0a1c2ac4"),Color.TRANSPARENT,2)
	draw_rect(Rect2(36,sh-30,308*sim.hero.stamina/100,4),ICE)
	var ids=["axe","meat",sim.pick() if sim.pick() else "pick",sim.bow() if sim.bow() else "bow","knife","wood","matches"]
	for j in ids.size():
		var id=ids[j]
		var at=cx-262+j*76
		var count=sim.count(id)
		var active=sim.hand==id
		var lift=5 if active else 0
		box(Rect2(at,sh-103-lift,67,74),Color("483524f5") if active else Color("091b29dd"),ORANGE if active else STROKE)
		if active:draw_rect(Rect2(at+8,sh-32-lift,51,3),ORANGE)
		icon(id,at+8,sh-92-lift,52,Color.WHITE if count else Color(1.,1.,1.,0.38))
		box(Rect2(at+3,sh-100-lift,18,19),Color("03111be0"),Color.TRANSPARENT,3)
		middle(["1","2","3","4","5","F","E"][j],at+3,sh-85-lift,18,14,ORANGE if active else PAPER,true)
		if j==3:count=sim.count("arrows")+sim.count("barrows")
		if j in [1,3,5,6]:label(str(count),at+14,sh-36-lift,16,PAPER,true,2,46,true)
	label("G    Пещера       M    Карта       Tab    Рюкзак",sw-429,sh-61,18,PAPER,true,2,394,true)
	label("Esc    Меню       H    Управление",sw-420,sh-32,15,MUTED,false,2,385,true)

func shade():
	draw_rect(Rect2(0,0,sw,sh),Color("04101bbd"))

func show_hunter(kind,r):
	if preview_3d:
		box(r,Color("162b36"),Color.TRANSPARENT,0)
		draw_texture_rect(tint_tex,r,false,Color("04131ae0"))
		draw_arc(r.get_center(),r.size.x*.43,0,TAU,92,Color("add3de15"),1.2,true)
		var h=r.size.y-50
		var width=h*520./720.
		draw_texture_rect(portraits[kind].get_texture(),Rect2(r.get_center().x-width*.5,r.position.y,width,h),false)
	else:
		draw_texture_rect(faces[kind],r,false)

func character_select():
	draw_rect(Rect2(0,0,sw,sh),Color("061421e8"))
	var x=sw*.5-390.
	var y=(sh-758.)*.5
	var edit=game.appearance_only
	middle("N I G H T    H U N T E R S",x,y+22,780,15,ORANGE,true)
	middle("СМЕНА ОБЛИКА" if edit else "ВЫБОР ПЕРСОНАЖА",x,y+71,780,40,PAPER,true)
	middle("Ваши вещи и прогресс сохранятся" if edit else "У обоих героев одинаковые навыки и стартовое снаряжение",x,y+104,780,16,MUTED)
	for i in 2:
		var kind=["male","female"][i]
		var left=x+i*400.
		var rect=Rect2(left,y+128,380,510)
		character_cards[kind]=rect
		var hover=hot(rect,"gender/"+kind)
		var active=kind==game.pending_gender
		show_hunter(kind,rect.grow(-3))
		if not active and not hover:draw_rect(rect.grow(-3),Color("03132148"))
		draw_texture_rect(portrait_fade,Rect2(left+3,y+506,374,130),false)
		draw_rect(rect,ORANGE if active else (ICE if hover else STROKE),false,3 if active else 1)
		box(Rect2(left+15,y+144,36,32),Color("0c1a21d4"),STROKE,4)
		middle(str(i+1),left+15,y+167,36,18,ORANGE if active else PAPER,true)
		if active:
			draw_circle(Vector2(left+344,y+162),16,ORANGE)
			draw_polyline(PackedVector2Array([Vector2(left+336,y+161),Vector2(left+342,y+167),Vector2(left+352,y+156)]),DEEP,3,true)
		label("ОХОТНИК" if not i else "ОХОТНИЦА",left+24,y+610,29,PAPER,true)
		if preview_3d:icon("sign_rotate",left+322,y+587,28,ICE)
	button("back","Назад   Esc",x,y+663,169,55)
	button("toggle_3d","Портреты   V" if preview_3d else "Модели 3D   V",x+181,y+663,199,55)
	button("accept_gender","Сохранить облик" if edit else "Начать поход    Enter",x+400,y+663,380,55,true)
	if preview_3d:middle("Удерживайте левую кнопку мыши и вращайте модель",x,y+746,780,15,MUTED)

func item_kind(k):
	if k in ["bow","ranger","knife"]:return "Оружие"
	if k in ["arrows","barrows"]:return "Боеприпасы"
	if k in ["skin","pack20","pack40","matches"]:return "Снаряжение"
	if k in ["meat","raw"]:return "Еда"
	if sim.tool(k):return "Инструмент"
	if k in ["hide","wpelt","bearhide","bone"]:return "Добыча"
	return "Материал"

func slot_card(r,k):
	if k=="":
		box(r,Color("0a1a23"),Color("95b1bb22"),5)
		return
	var hover=hot(r,"slot/"+k)
	var chosen=k==selection
	var equipped=k==sim.hand
	var edge=ORANGE if chosen else (ICE if equipped or hover else STROKE)
	box(r,Color("47372a") if chosen else (Color("324652") if hover else Color("1d3441")),edge,5)
	var extent=r.size.x*.77
	icon(k,r.get_center().x-extent*.5,r.get_center().y-extent*.5-1,extent)
	if equipped:
		draw_rect(Rect2(r.position.x+5,r.end.y-5,r.size.x-10,3),ICE)
	if not sim.tool(k):
		var n=str(sim.count(k))
		if k=="skin":n=str(sim.sips)+"/"+str(int(sim.rules.gear.sips))
		var w=maxi(20,n.length()*9+8)
		box(Rect2(r.end.x-w-3,r.end.y-21,w,18),Color("03121ced"),Color.TRANSPARENT,3)
		middle(n,r.end.x-w-3,r.end.y-7,w,14,PAPER,true)

func inventory():
	shade()
	var x=(sw-1360.)*.5
	var y=(sh-754.)*.5
	box(Rect2(x,y,1360,754),Color("0a1a24fc"),STROKE,12)
	var bag=x+378
	var forge=x+851
	label("ПЕРСОНАЖ",x+26,y+48,25,PAPER,true)
	button("appearance","Сменить облик",x+177,y+17,160,40)
	icon("sign_bag",bag,y+23,26,ICE)
	label("РЮКЗАК",bag+37,y+48,25,PAPER,true)
	label("%d / %d"%[sim.pack.size(),sim.capacity],bag+296,y+47,21,ICE,true,2,134)
	icon("sign_anvil",forge,y+23,27,ICE)
	label("РЕМЕСЛО",forge+38,y+48,25,PAPER,true)
	button("resume","Закрыть   Tab",x+1174,y+17,160,40)
	line(x+25,y+71,1310)
	draw_line(Vector2(x+357,y+86),Vector2(x+357,y+692),STROKE,1.)
	draw_line(Vector2(x+829,y+86),Vector2(x+829,y+692),STROKE,1.)
	turn_area=Rect2(x+26,y+90,312,416)
	show_hunter(sim.gender,turn_area)
	draw_texture_rect(portrait_fade,Rect2(x+26,y+405,312,101),false)
	draw_rect(turn_area,STROKE,false,1)
	label("ОХОТНИЦА" if sim.gender=="female" else "ОХОТНИК",x+42,y+483,21,PAPER,true)
	button("toggle_3d","Портрет" if preview_3d else "Модель 3D",x+192,y+454,132,39)
	icon("sign_rotate",x+29,y+518,23,ICE)
	label("Потяните мышью для поворота",x+60,y+536,14,MUTED)
	for i in 4:
		var at=y+568+35*i
		var value=sim.hero[VITALS[i]]
		icon("sign_"+VITALS[i],x+29,at-17,21,COLORS[i])
		label(VITAL_NAMES[i],x+60,at,16)
		label(str(ceili(value)),x+273,at,16,PAPER,true,2,60)
		draw_rect(Rect2(x+60,at+7,273,3),STROKE)
		draw_rect(Rect2(x+60,at+7,value*2.73,3),COLORS[i])
	var cards=sim.pack.keys()
	if selection not in cards:selection=sim.hand
	var columns=8 if sim.capacity==40 else 5
	var step=436./columns
	var rows=sim.capacity/columns
	for i in sim.capacity:
		var cell=Rect2(bag+(i%columns)*step,y+90+floori(float(i)/columns)*step,step-6,step-6)
		slot_card(cell,cards[i] if cards.size()>i else "")
	var floor_y=y+90+rows*step+12
	draw_rect(Rect2(bag,floor_y,10,3),ICE)
	label("В руках",bag+18,floor_y+6,15,MUTED)
	label(sim.item(sim.hand),bag+113,floor_y+6,16,PAPER,true,2,316)
	var top=floor_y+25
	var bottom=y+633
	var brief=Rect2(bag,top,430,bottom-top)
	box(brief,Color("112836"),STROKE,7)
	var desc=sim.rules.items[selection][1]
	if selection=="skin":desc="Глотков осталось %d из %d. Наполните бурдюк у озера."%[sim.sips,sim.rules.gear.sips]
	var large=sim.capacity==10
	var extent=165 if large else (132 if sim.capacity==40 else 105)
	var tx=bag+18 if large else bag+extent+32
	var tw=394 if large else 412-extent-32
	var ty=top+extent+42 if large else top+30
	if large:
		icon(selection,bag+215-extent*.5,top+14,extent)
	else:
		icon(selection,bag+16,brief.get_center().y-extent*.5,extent)
	label(item_kind(selection).to_upper(),tx,ty,14,ICE,true,0,tw)
	label(sim.item(selection),tx,ty+32,23,ORANGE,true,0,tw)
	var desc_px=15
	while desc_px>12 and regular.get_multiline_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,tw,desc_px).y>bottom-ty-53:
		desc_px-=1
	draw_multiline_string(regular,Vector2(tx,ty+58),desc,HORIZONTAL_ALIGNMENT_LEFT,tw,desc_px,5,MUTED)
	if sim.tool(selection) or selection in ["meat","skin","raw"]:
		var action="Взять" if sim.tool(selection) else {"meat":"Съесть","skin":"Выпить","raw":"Жарить"}.get(selection,"")
		if sim.hand==selection:action="В руках"
		button("use/"+selection,action,bag,y+646,209 if selection!="axe" else 430,45,true)
	if selection!="axe":button("drop/"+selection,"Выложить",bag+221,y+646,209,45)
	for i in sim.rules.recipes.size():
		var r=sim.rules.recipes[i]
		var at_y=y+89+i*55
		var rect=Rect2(forge,at_y,484,50)
		var hover=hot(rect,"make/"+r.id)
		var err=sim.recipe(r,false)
		var ready=err==""
		box(rect,Color("2a4250") if hover else (Color("173937") if ready else Color("122733")),ORANGE if hover else (Color("467963") if ready else Color("ffffff11")),5)
		icon(r.id,forge+7,at_y+4,42)
		var dest=sim.item(r.id)+(" × "+str(int(r.n)) if r.has("n") else "")
		label(dest,forge+61,at_y+21,17,PAPER,true,0,307)
		var parts=[]
		for k in r.cost:parts.append("%s %d/%d"%[sim.item(k),sim.count(k),r.cost[k]])
		label("  ·  ".join(parts),forge+61,at_y+40,13,ICE if ready else MUTED,false,0,315)
		var why="Есть" if "уже" in err.to_lower() or "лучше" in err else "Нет сырья"
		if err==sim.FULL:why="Нет места"
		elif sim.lit_timer>0:why="Розжиг"
		if ready:box(Rect2(forge+383,at_y+9,91,32),Color("316653"),Color.TRANSPARENT,4)
		middle("Создать" if ready else why,forge+383,at_y+30,91,14,Color("caffdf") if ready else MUTED,true)
	line(x+25,y+707,1310)
	var tip=sim.message if sim.message_time>0 else "Выберите предмет в рюкзаке или нажмите на рецепт, чтобы создать его."
	label(tip,x+27,y+736,16,ORANGE if sim.message_time>0 else MUTED,false,0,1020)
	label("Поход на паузе",x+1075,y+736,15,MUTED,false,2,260)

func map_coord(p):
	return map_area.position+map_area.size*Vector2(0.5+p.x/1000.,0.5-p.y/1000.)

func map_panel():
	shade()
	var h=minf(sh-80,sw-440)
	var x=(sw-h-338)*0.5
	var y=(sh-h)*0.5
	map_area=Rect2(x,y,h,h)
	box(Rect2(x-12,y-12,h+362,h+24),PANEL,STROKE,12)
	draw_texture_rect(atlas,map_area,false)
	for a in sim.actors:
		if a.species=="deer" and a.hp<=0 and not a.harvested:draw_circle(map_coord(a.p),5,Color("80351a"))
	for f in sim.fires:
		var center=map_coord(f.p)
		draw_circle(center,11,DEEP)
		icon("sign_fire",center.x-8,center.y-9,17,ORANGE if f.life>0 else MUTED)
	if sim.marker!=null:
		var m=map_coord(sim.marker)
		draw_circle(m,11,DEEP)
		draw_circle(m,8,ORANGE)
	var q=map_coord(sim.p)
	var poly=PackedVector2Array()
	for d in [Vector2(0,-16),Vector2(11,14),Vector2(0,9),Vector2(-11,14),Vector2(0,-16)]:poly.append(q+d.rotated(sim.yaw))
	draw_polyline(poly,PAPER,5.,true)
	draw_colored_polygon(poly,Color("e4593f"))
	var l=x+h+34
	label("КАРТА МЕСТНОСТИ",l,y+50,28,PAPER,true)
	label("1 × 1 км     /     Клетка 100 м",l,y+86,17,MUTED)
	line(l,y+112,259)
	label("ВАШИ КООРДИНАТЫ",l,y+159,18,ICE,true)
	label("X  %d      Z  %d"%[500+sim.p.x,500+sim.p.y],l,y+202,29,PAPER,true)
	label("До Серной пещеры   %d м"%sim.p.distance_to(sim.SOUTH),l,y+250,18)
	label("Установите метку щелчком",l,y+328,17,MUTED)
	label("по карте. Нажмите на неё",l,y+355,17,MUTED)
	label("повторно для удаления.",l,y+382,17,MUTED)
	if sim.marker!=null:
		label("До метки    %d м"%sim.marker.distance_to(sim.p),l,y+442,23,ORANGE,true)
		button("clear_marker","Снять метку",l,y+467,272)
	button("resume","Вернуться     M",l,y+h-73,272,46,true)

func gallery():
	draw_texture_rect(shade_tex,Rect2(0,0,sw,150),false)
	draw_texture_rect(shade_tex,Rect2(0,sh,sw,-160),false)
	label("СВЕТ И ЗВУК",46,58,27,PAPER,true,0,-1,true)
	label("Демонстрация     /     Поход на паузе",46,89,16,ICE,false,0,-1,true)
	button("back","В меню    Esc",sw-203,31,158)
	var gallery_names=["Стая","Закат","Сияние","Костёр","Олень","Медведь","Ельник","Волк","Озеро","Пещера"]
	var stride=minf(136.,(sw-56.)/10.)
	for j in 10:
		button("demo/"+str(j),str((j+1)%10)+"  "+gallery_names[j],sw*.5-5*stride+j*stride+3,sh-85,stride-6,47,j==game.demo_id)

func dialog():
	shade()
	var x=sw/2.-318
	var h={"help":694,"settings":710,"dead":375,"confirm":302}.get(mode,355)
	var y=(sh-h)*0.5
	box(Rect2(x,y,636,h),PANEL,STROKE,14)
	label({"help":"УПРАВЛЕНИЕ","settings":"НАСТРОЙКИ","dead":"ПОХОД ОКОНЧЕН","confirm":"НОВЫЙ ПОХОД"}.get(mode,""),x+38,y+59,30,PAPER,true)
	line(x+39,y+81,558)
	match mode:
		"help":
			var help=[["W A S D","Движение · Shift для бега · Пробел для прыжка"],["Мышь","Обзор · Стрелками тоже можно осмотреться"],["ЛКМ","Удар или выстрел. Удерживайте для рубки"],["E","Собрать, зажечь, пить, разделать, жарить, обыскать"],["F","Сложить костёр или подбросить полено"],["R   /   Q","Подобрать с земли  /  выпить из бурдюка"],["1   /   2","Достать топор  /  съесть мясо"],["3   4   5","Кирка, лук и нож"],["Tab   /   I","Рюкзак, персонаж и ремесло"],["M   /   G","Карта  /  повернуться к пещере или выходу"],["Esc   /   P","Пауза и настройки"],["F3    F11","Счётчик FPS  /  полный экран"]]
			for i in help.size():
				var b=y+113+39*i
				label(help[i][0],x+38,b,17,ORANGE,true,0,105)
				label(help[i][1],x+162,b,16,PAPER,false,0,436)
			label("Для первого огня нужны 3 полена и 1 спичка.",x+38,y+595,17,ICE)
			button("back","Назад",x+38,y+h-72,560,44,true)
		"settings":
			var c=game.config
			for i in 6:
				var at=y+92+i*47
				label(["Общая громкость","Лес, вода и костёр","Животные","Действия игрока","Фоновая музыка","Чувствительность мыши"][i],x+38,at+27,17)
				var key=["volume","forest","fauna","actions","music","sense"][i]
				button(key+"-","−",x+350,at,53,41)
				middle("%d%%"%roundi(c[key]*100.),x+406,at+27,132,17,ICE,true)
				button(key+"+","+",x+544,at,53,41)
			button("audio","Звук включён" if c.audio else "Звук выключен",x+38,y+378,560)
			button("quality","Графика    ·    "+["Стандартная","Высокая","Быстрая"][c.quality],x+38,y+431,560)
			button("fps","Скрыть FPS" if c.fps else "Показать FPS",x+38,y+484,560)
			button("fullscreen","Оконный режим" if c.fullscreen else "Полный экран",x+38,y+539,560)
			middle("Godot 4.8     /     "+RenderingServer.get_video_adapter_name(),x+38,y+610,560,14,MUTED)
			button("back","Назад",x+38,y+h-72,560,44,true)
		"confirm":
			label("Начать новый поход?",x+38,y+135,23,PAPER,true)
			label("Сохранение текущего похода будет заменено.",x+38,y+172,18,MUTED)
			button("back","Отмена",x+38,y+221,271)
			button("begin","Выбрать персонажа",x+329,y+221,269,44,true)
		"dead":
			label(sim.death,x+38,y+132,26,ORANGE,true)
			label("Время в лесу    %s      /      Пройдено    %d м"%[elapsed(sim.clock),sim.stats.distance],x+38,y+176,19)
			label("Олени   %d       Волки   %d       Медведи   %d"%[sim.stats.kills,sim.stats.wolfKills,sim.stats.bearKills],x+38,y+212,18,MUTED)
			button("begin","Новый поход",x+38,y+249,560,44,true)
			button("exit","Выйти",x+38,y+305,560)

