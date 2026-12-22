extends "res://scripts/wildlife.gd"
signal tree_fell(obj,direction)
signal strike(obj)
var jump_speed=0.
var walk=0.
var step_dist=0.
var lighting=null
var marker=null
var shaking=0.
var warning=0.
var completed=false

func start():
	populate()
	env=climate(clock)

func face_cave():
	if lit_timer>0:return
	var within=inside(p)
	var to_mine=p.distance_to(MINE)<(60 if within else 120)
	var dest=MINE+Vector2(0,-12 if within else 3) if to_mine else Vector2(0,-44 if within else (-47 if p.y < -52 else -55))
	yaw=angle_to(dest-p)
	pitch=-0.065
	say("Выход из пещеры" if within else ("Рудник · Вход с юга" if to_mine else "Серная пещера · Вход со стороны озера"))

func focus(f):
	look(f.p,height(f.p)+0.34)

func wood_fire():
	if lit_timer>0:return
	if inside(p):
		say("Костёр можно сложить под открытым небом")
		return
	var f=nearest_fire(p,2.72)
	if f!=null and not f.used:
		focus(f)
		say("Дрова сложены. Нажмите E, чтобы зажечь")
		return
	if f!=null and f.life>0:
		if count("wood") and f.life<=540:
			f.life+=60
			update_pack({"wood":-1})
			cue("wood")
			say("Добавлено полено · +60 с")
		else:say("Костёр уже горит")
		return
	var cost=int(rules.survival.firewood)
	if count("wood")<cost:
		say("Нужно %d полена. Срубите одну ель"%cost)
		return
	if f==null:
		for off in [0,0.38,-0.38,0.73,-0.73,1.34,-1.34,1.94,-1.94,PI]:
			var q=p+face(yaw+off)*1.68
			if inside(q) or edge(q)<1.9 or wall(q,1) or not clear_ground(q,0.71) or absf(height(q)-height(p))>0.58:continue
			if nearest_fire(q,1.6)!=null:continue
			f={"p":q,"used":false,"life":0.0}
			fires.append(f)
			break
	if f==null:
		say("Найдите ровное место вдали от воды и камней")
		return
	f.used=false
	f.life=0.
	update_pack({"wood":-cost})
	focus(f)
	cue("wood")
	say("Костёр сложен · Нажмите E для розжига")
	changed.emit()

func ignite(f):
	if f==null or f.used or f.life>0 or p.distance_to(f.p)>2.72 or lit_timer>0:return
	if not count("matches"):
		say("Нет спичек. В Tab соедините полено и серу")
		return
	swing=0.
	hit_object=null
	lit_timer=rules.survival.matchTime
	lighting=f
	focus(f)
	message_time=0.
	cue("match")

func resource(kinds):
	var best=null
	var rank=INF
	var list=around(p,4.2)
	if inside(p):list.append_array(veins)
	for o in list:
		if not o.k in kinds or depleted(o):continue
		var distance=p.distance_to(o.p)
		var a=absf(angle_difference(yaw,angle_to(o.p-p)))
		var tree=o.k=="tree"
		if distance>(2.22 if tree else 2.5)+o.r or a>1.49 or pitch>0.98:continue
		var elevation=o.y+(1.1 if tree else (0.84 if rules.ore.has(o.k) else o.s*0.48))
		var score=a+distance*0.2+absf(pitch-atan2(elevation-eye(),distance))*0.62
		if tree and count("wood")<3 and not stats.lit:score-=0.6
		if score<rank:
			rank=score
			best=o
	return best

func hits(o,k):
	if o.k=="tree":return int(rules.survival.hits)
	return maxi(1,3-pick_level(k))

func melee_target():
	var best=null
	var nearest=3.0
	for w in actors:
		if w.species=="deer" or w.hp<=0:continue
		var dist=p.distance_to(w.p)
		if dist<nearest and absf(angle_difference(yaw,angle_to(w.p-p)))<1.38:
			nearest=dist
			best=w
	return best

func action():
	if lit_timer>0:return ["","Разжигаете огонь","",null]
	var corpse=body()
	if corpse!=null:return ["E","Разделать добычу" if count("knife") else "Для разделки нужен нож","harvest",corpse]
	var f=nearest_fire(p,2.72)
	if f!=null and not f.used:return ["E","Зажечь спичкой" if count("matches") else "Нужна спичка · Tab","light",f]
	if count("raw") and nearest_fire(p,2.85,true)!=null:return ["E","Поджарить оленину","cook",null]
	if near_water(p):return ["E","Напиться и наполнить бурдюк" if count("skin") else "Напиться из озера","drink",null]
	if p.distance_to(CACHE)<2.95 and chest_ready():return ["E","Взять вещи из сундука","loot",null]
	if is_bow():
		var victim=target()
		if victim!=null:return ["ЛКМ","Выстрелить" if count("arrows")+count("barrows") else "Нужны стрелы","shot",victim]
	var d=nearest_drop(p)
	if d!=null:return ["R","%s × %d"%[item(d.id),d.n],"take",d]
	if melee_target()!=null and (hand=="axe" or pick_level(hand)):return ["ЛКМ","Ударить хищника","attack",null]
	var o=resource(["rock","ore","iron","copper"] if pick_level(hand) else ["tree","rock","ore","iron","copper"])
	if o==null and pick_level(hand):o=resource(["tree"])
	if o!=null:
		var id="axe" if o.k=="tree" or not pick() else pick()
		var verb="Рубить ель" if o.k=="tree" else "Отколоть камень"
		if rules.ore.has(o.k):
			var ore=rules.ore[o.k]
			if pick_level(id)<ore.level:return ["Tab",ore.need.replace(" · Tab",""),"need",o]
			verb="Добыть "+ore.name
		var key="ЛКМ" if hand==id or (o.k=="rock" and hand=="axe") else "E"
		return [key,"%s    %d / %d"%[verb,notches.get(o.id,0),hits(o,hand if key=="ЛКМ" else id)],"gather",o]
	if f!=null:
		if f.life>0 and count("wood"):return ["F","Подбросить полено","fuel",f]
		if f.life<=0:return ["F","Сложить новые дрова","fuel",f]
	return ["","","",null]

func interact():
	if lit_timer>0 or death!="":return
	var act=action()
	var o=act[3]
	match act[2]:
		"harvest":harvest(o)
		"cook":cook()
		"drink":drink()
		"light":ignite(o)
		"loot":take_cache()
		"shot":shoot()
		"take":pickup()
		"attack":use_hand()
		"fuel":wood_fire()
		"need":say(act[1])
		"gather":
			if swing>0:return
			equip("axe" if o.k=="tree" or not pick() else pick())
			use_hand(o)
		_:say("Подойдите ближе и повернитесь к цели")

func use_hand(o=null):
	if swing>0 or lit_timer>0 or death!="":return
	if is_bow():
		shoot()
		return
	if hand=="knife":
		var b=body()
		if b!=null:harvest(b)
		else:say("Для разделки подойдите к добыче")
		return
	if o==null:o=melee_target()
	if o==null:o=resource(["rock","ore","iron","copper"] if pick_level(hand) else ["tree","rock","ore","iron","copper"])
	if o!=null and not o.has("species"):
		if rules.ore.has(o.k) and pick_level(hand)<rules.ore[o.k].level:
			say(rules.ore[o.k].need)
			return
		var result="wood" if o.k=="tree" else ("stone" if o.k=="rock" else rules.ore[o.k].item)
		if update_pack({result:1},false)!="":
			say(FULL)
			return
		look(o.p,o.y+(1.16 if o.k=="tree" else (0.82 if o.k!="rock" else o.s*0.54)))
	elif o==null and warning<=0:
		say("Подойдите к ели или валуну" if hand=="axe" else "Подойдите к валуну или жиле",1.3)
		warning=2.5
	swing=0.57
	hit_object=o
	cue("swing")

func resolve_hit(o):
	if o==null:return
	if o.has("species"):
		if p.distance_to(o.p)<3.2:hurt(o,1 if o.species=="bear" else 1.5)
		return
	if cut.has(o.id) or depleted(o) or p.distance_to(o.p)>2.79+o.r:return
	var tree=o.k=="tree"
	var ore=rules.ore.has(o.k)
	if (tree and hand!="axe") or (ore and pick_level(hand)<rules.ore[o.k].level):return
	var output="wood" if tree else ("stone" if not ore else rules.ore[o.k].item)
	var amount=3
	if ore:amount=2 if hand=="steel" or (hand=="heavy" and o.k=="ore") else 1
	if update_pack({output:amount},false)!="":
		say(FULL)
		return
	notches[o.id]=int(notches.get(o.id,0))+1
	shaking=0.11
	strike.emit(o)
	cue("chop" if tree else "stone")
	if notches[o.id]<hits(o,hand):return
	notches.erase(o.id)
	update_pack({output:amount})
	if tree:
		cut[o.id]=true
		tree_fell.emit(o,yaw)
		cue("snap",o.p)
	else:
		cue("ore",o.p)
		cooldown[o.id]=clock+(90 if o.k=="ore" else (rules.gear.oreRespawn if ore else 36))
	say("%s × %d"%[item(output),amount],1.7)
	changed.emit()

func move(dt,axis,sprint):
	sprint=sprint and axis.length()>0.05 and hero.stamina>2
	hero.stamina=clampf(hero.stamina+dt*(-17 if sprint else 10),0,100)
	var airborne=jump>0.
	jump_speed-=13*dt
	jump+=jump_speed*dt
	if jump<0:
		jump=0.
		jump_speed=0.
	var old=p
	if axis.length()>0.05 and lit_timer<=0:
		var v=(face(yaw)*axis.y+face(yaw+PI/2)*axis.x).limit_length()*(6.6 if sprint else 3.85)*(0.67 if hero.heat<=0 else 1.)*dt
		if clear_ground(p+Vector2(v.x,0)):p.x+=v.x
		if clear_ground(p+Vector2(0,v.y)):p.y+=v.y
		if p==old and warning<=0:
			if near_water(p):say("Впереди вода · E напиться")
			if maxf(absf(p.x),absf(p.y))>499:say("Граница карты")
			warning=3.
	var d=p.distance_to(old)
	walk=lerpf(walk,1. if d>0 and jump<=0 else 0.,minf(1,dt*9))
	stats.distance+=d
	if airborne and jump<=0.:
		step_dist=0.
		cue("landing")
	elif jump<=0.:
		step_dist+=d
		var interval=1.88 if sprint else 1.55
		if d>0. and step_dist>=interval:
			step_dist-=interval
			cue("run" if sprint else "step")
	return d>0

func tick(dt,axis=Vector2.ZERO,sprinting=false,holding=false):
	if death!="":return
	clock+=dt
	var phase=env.phase
	env=climate(clock)
	if env.phase!=phase:say(env.phase+" · "+str(roundi(env.temp))+" °C")
	wildlife(dt)
	if death!="":return
	arrow_step(dt)
	if chest.at>0 and clock>=chest.at and p.distance_to(CACHE)>14:
		chest={"ranger":1,"knife":1,"arrows":8,"at":0.}
		changed.emit()
	shaking=maxf(0,shaking-dt)
	damage_flash=maxf(0,damage_flash-dt)
	hit_flash=maxf(0,hit_flash-dt)
	message_time-=dt
	warning-=dt
	if lit_timer>0:
		lit_timer=maxf(0,lit_timer-dt)
		if lit_timer<=0:
			if lighting!=null and count("matches") and p.distance_to(lighting.p)<=2.72:
				update_pack({"matches":-1})
				lighting.life=rules.survival.fireTime
				lighting.used=true
				stats.lit+=1
				say("Костёр горит. Стойте рядом, чтобы согреться")
				cue("lit")
				changed.emit()
			lighting=null
	else:
		if holding and swing<=0 and not is_bow() and hand!="knife":use_hand()
		var before=swing
		swing=maxf(0,swing-dt)
		if before>0.29 and swing<=0.29:
			resolve_hit(hit_object)
			hit_object=null
	var walking=move(dt,axis,sprinting)
	for f in fires:
		if f.life<=0:continue
		f.life=maxf(0,f.life-dt)
		if not f.life:
			if p.distance_to(f.p)<25:say("Костёр погас. Нужны новые дрова")
			changed.emit()
	var cfg=rules.survival
	var flame=nearest_fire(p,cfg.heatRadius,true)
	var old=hero.heat
	var rate=4.8-0.78*p.distance_to(flame.p) if flame!=null else -cfg.freeze*(env.temp/cfg.air)*(0.48 if inside(p) else 1.)
	hero.heat=clampf(hero.heat+rate*dt,0,100)
	if flame!=null and hero.heat>=90:stats.warmed=true
	if old>25 and hero.heat<=25:say("Вы замерзаете. Срочно разведите огонь!",4)
	hero.water=maxf(0,hero.water-(cfg.waterLoss+(0.09 if walking else 0.))*dt)
	hero.food=maxf(0,hero.food-(cfg.foodLoss+(0.059 if walking else 0.))*dt)
	if hero.heat<=0:harm(2.7*dt,"Переохлаждение")
	elif hero.water<=0:harm(1.75*dt,"Обезвоживание")
	elif hero.food<=0:harm(1.08*dt,"Истощение")
	elif flame!=null and hero.food>30 and hero.water>30:hero.hp=minf(100,hero.hp+dt*0.47)
	if marker!=null and p.distance_to(marker)<3:
		marker=null
		say("Вы у цели")
	if not completed and stats.warmed and stats.ate and stats.drank and stats.made.has("matches") and stats.cooked:
		completed=true
		say("Вы освоили основы выживания. Поход продолжается",5)

func objective():
	for w in actors:
		if w.hp>0 and w.species=="bear" and w.mode in ["chase","swipe"]:return ["Медвежье логово","Стреляйте или уходите из котловины"]
	for w in actors:
		if w.hp>0 and w.species=="wolf" and p.distance_to(w.p)<42:return ["Волчья стая","Оставайтесь у огня" if safe_spot() else "Ищите укрытие или разожгите огонь"]
	if inside(p):
		if p.y>250:return ["Рудник","Усиленная кирка для железа, стальная для меди"]
		if chest_ready():return ["Серная пещера","Найдите сундук под фонарём"]
		if not count("sulfur"):return ["Запас спичек","Киркой разбейте жёлтую жилу"]
		return ["Путь к озеру","G    Повернуться к выходу"]
	if nearest_fire(p,1000,true)==null and count("matches"):
		for f in fires:
			if not f.used:return ["Первый огонь","E    Зажгите сложенные дрова"]
		if count("wood")<3:return ["Первый огонь","Рубите ель топором    %d / 3"%count("wood")]
		return ["Первый огонь","F    Сложите костёр"]
	if not stats.warmed and nearest_fire(p,4.5,true)!=null:return ["Первый огонь","Согрейтесь до 90%"]
	if hero.water<25:return ["Вода","E    Напейтесь у берега озера"]
	if hero.food<25 and count("meat"):return ["Привал","2    Съешьте мясо"]
	if not count("matches") or not stats.made.has("matches"):
		if not count("sulfur") and not pick():
			if count("stone")<2:return ["Каменная кирка","Отколите камень от валуна топором"]
			if not count("wood"):return ["Каменная кирка","Срубите ещё одну ель"]
			return ["Каменная кирка","Tab    Сделайте кирку"]
		if not count("wood"):return ["Запас спичек","Заготовьте дрова"]
		if not count("sulfur"):return ["Запас спичек","G    Повернуться к Серной пещере"]
		return ["Запас спичек","Tab    Соедините серу и полено"]
	if count("raw"):return ["Ужин","E    Поджарьте мясо у огня"]
	if not stats.cooked:return ["Охота","Добудьте оленя. Для разделки нужен нож"]
	if not stats.drank:return ["Чистая вода","E    Напейтесь из озера"]
	if not stats.ate:return ["Привал","2    Съешьте мясо"]
	return ["Выживание","Пройдено %d м"%roundi(stats.distance)]

# Save data only. Animation, input, and object references do not cross saves.
const SAVE_KEYS=["clock","hero","p","yaw","pitch","pack","capacity","sips","hand","gender","stats","drops","chest","cut","notches","cooldown","fires","actors","blood_until","scent","wolf_timer","night_no","packs","sequence","pack_state","roar_time","marker","completed","death","arrows","shot_cd"]
const FILE="user://expedition_011.save"
func save_run(path=FILE):
	var data={"schema":9,"rng":rng.state,"seed":world.seed}
	for key in SAVE_KEYS:data[key]=get(key)
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_var(data,false)
	f.flush()
	if f.get_error()!=OK:return false
	f.close()
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path,path+".bak")!=OK:return false
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:return false
	dirty=false
	return true

func load_run(path=FILE):
	for file in [path,path+".bak"]:
		if not FileAccess.file_exists(file):continue
		var f=FileAccess.open(file,FileAccess.READ)
		if f==null or f.get_length()<8 or f.get_length()>16000000:continue
		var data=f.get_var(false)
		f.close()
		if not data is Dictionary or not data.get("schema") in [8,9] or data.get("seed")!=world.seed:continue
		# 0.10 saves predate character selection. They continue as the male survivor.
		if data.get("schema")==8:data.gender="male"
		if not data.has_all(SAVE_KEYS):continue
		if not data.pack is Dictionary or not data.p is Vector2 or not data.p.is_finite() or not data.hero is Dictionary or not data.actors is Array:continue
		if not data.capacity in [10,20,40] or data.pack.size()>data.capacity or not data.pack.has("axe") or not data.pack.has(data.hand) or not tool(data.hand) or not data.gender in ["male","female"]:continue
		if not data.hero.has_all(["hp","heat","water","food","stamina"]) or not data.has("rng"):continue
		var ok=true
		for k in data.pack:
			if not rules.items.has(k) or not data.pack[k] is int or data.pack[k]<1 or (tool(k) and data.pack[k]!=1):ok=false
		if not ok:continue
		for key in SAVE_KEYS:set(key,data[key])
		rng.state=data.rng
		env=climate(clock)
		swing=0.
		lighting=null
		lit_timer=0.
		hit_object=null
		dirty=false
		return true
	return false

