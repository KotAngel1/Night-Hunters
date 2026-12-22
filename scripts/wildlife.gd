extends "res://scripts/inventory.gd"
var actors=[]
var scent=[]
var env={"hour":11.0,"daylight":1.0,"temp":-20.0,"phase":"День","night":false}
var blood_until=0.0
var wolf_timer=25.0
var packs=0
var night_no=-9
var pack_state={}
var sequence=0
var roar_time=-30.0
var arrows=[]
var shot_cd=0.0
var rng=RandomNumberGenerator.new()

func new_animal(species,q,a):
	sequence+=1
	var life=rules.bear.hp if species=="bear" else (rules.wolf.hp if species=="wolf" else 2)
	var w={"id":sequence,"species":species,"p":q,"home":q,"goal":q,"yaw":a,"hp":life,"speed":0.0,"stride":rng.randf_range(0,TAU),"mode":"rest","timer":8.0,"hurt":0.0,"harvested":false,"dead_at":0.0,"cd":0.0,"flee":0.0,"back":0.0,"dir":1 if sequence%2 else -1,"angle":a,"delay":0.0,"attack":0.0,"leave":0.0,"trail":-1.0,"pause":0.0}
	actors.append(w)
	return w

func populate():
	rng.seed=int(world.seed)
	for info in world.herd:
		var d=new_animal("deer",Vector2(info[0],info[1]),info[2])
		d.timer=info[3]
	for info in world.bears:
		var b=new_animal("bear",Vector2(info[0],info[1]),info[2])
		b.timer=rng.randf_range(1,6)

func climate(t):
	var c=rules.climate
	var hour=fposmod(c.startHour+24*t/c.dayLength,24.)
	var light=smoothstep(-0.55,-0.05,-cos(hour/24.*TAU))
	return {"hour":hour,"daylight":light,"temp":lerpf(c.tempNight,c.tempDay,light),"phase":"День" if light>0.9 else ("Ночь" if light<0.1 else ("Утро" if hour<12 else "Вечер")),"night":light<0.35}

func fear(f):
	return rules.wolf.fearBase+rules.wolf.fearExtra*clampf(f.life/rules.wolf.fearFull,0,1)

func safe_spot():
	if inside(p):return true
	for f in fires:
		if f.life>0 and p.distance_to(f.p)<fear(f)-0.5:return true
	return false

func animal_can(w,q):
	if inside(q) or not clear_ground(q,0.82 if w.species=="bear" else 0.41):return false
	if w.species=="wolf":
		for f in fires:
			if f.life>0 and q.distance_to(f.p)<minf(fear(f),w.p.distance_to(f.p)):return false
	if w.species=="deer" and edge(q)<0.71:return false
	return true

func travel(w,to,speed,dt):
	w.speed=0.
	if speed<=0.01 or w.p.distance_to(to)<0.12:return
	var angle=angle_to(to-w.p)
	var distance=speed*dt
	for offset in [0.,0.46,-0.46,0.91,-0.91,1.43,-1.43,2.1,-2.1]:
		var move=face(angle+offset)
		if not animal_can(w,w.p+move*maxf(0.55,distance)):continue
		if not animal_can(w,w.p+move*distance):continue
		w.p+=move*distance
		w.yaw=rotate_toward(w.yaw,angle+offset,dt*6.2)
		w.speed=speed
		w.stride+=distance*(2.6 if w.species=="bear" else 4.05)
		return

func deer_ai(d,dist,dt):
	if dist>85:return
	d.timer-=dt
	if dist<4.35 and d.flee<=0:
		d.flee=1.84
		d.yaw=angle_to(d.p-p)
	if d.flee>0:
		d.flee-=dt
		d.mode="flee"
		travel(d,d.p+face(d.yaw)*6,4.7,dt)
		if d.flee<=0:
			d.mode="rest"
			d.timer=6.7
		return
	if d.timer<=0:
		if d.mode=="walk":
			d.mode="rest"
			d.timer=rng.randf_range(7,14)
		else:
			d.mode="walk"
			d.yaw=angle_to(d.home-d.p) if d.p.distance_to(d.home)>6 else d.yaw+rng.randf_range(-1.85,1.85)
			d.timer=rng.randf_range(2,5)
	if d.mode=="walk":travel(d,d.p+face(d.yaw)*3,0.68,dt)
	else:d.speed=0.

func bear_ai(b,dist,dt):
	var c=rules.bear
	var from_lair=p.distance_to(LAIR)
	var was=b.mode in ["chase","swipe"]
	var hunt=dist<180 and from_lair<c.keep if was else dist<c.aggro and from_lair<c.leash
	if hunt and not was:
		b.mode="chase"
		if clock-roar_time>8:
			roar_time=clock
			cue("roar",b.p)
			say("Медведь учуял вас. Бегите или стреляйте!",4)
	elif was and not hunt:b.mode="return"
	if b.hurt>0:
		b.speed=0.
		return
	if hunt:
		if dist<c.reach:
			b.speed=0.
			b.mode="swipe"
			b.yaw=rotate_toward(b.yaw,angle_to(p-b.p),6.*dt)
			if b.cd<=0:
				b.cd=c.swipeCd
				cue("swipe",b.p)
				harm(c.swipe,"Вас задрал медведь")
		else:
			b.mode="chase"
			travel(b,p,c.run if dist>10 else c.close,dt)
	elif b.mode=="return":
		b.hp=minf(c.hp,b.hp+0.25*dt)
		travel(b,b.home,3.4,dt)
		if b.p.distance_to(b.home)<5:b.mode="rest"
	elif from_lair<220:
		b.timer-=dt
		if b.timer<=0:
			b.timer=rng.randf_range(5,11)
			b.goal=b.home+face(rng.randf_range(0,TAU))*rng.randf_range(2,18)
		travel(b,b.goal,c.rest if b.p.distance_to(b.goal)>1.2 else 0.,dt)

func spawn_pack():
	var spawn=null
	for i in 45:
		var at=p+face(rng.randf_range(0,TAU))*rng.randf_range(62,85)
		if i<23 and scent.size():
			var foot=scent[rng.randi_range(0,scent.size()-1)]
			if foot[0].distance_to(p)>55 and foot[0].distance_to(p)<115:at=foot[0]
		if not inside(at) and clear_ground(at,0.45):
			spawn=at
			break
	if spawn==null:
		wolf_timer=15
		return
	var cfg=rules.wolf
	for i in mini(4,2+floori(maxf(0,night_no)/2.)):
		var q=spawn
		for j in 12:
			var r=spawn+Vector2(rng.randf_range(-5,5),rng.randf_range(-5,5))
			if not inside(r) and clear_ground(r,0.45):
				q=r
				break
		var w=new_animal("wolf",q,angle_to(p-q))
		w.mode="seek"
		w.timer=0.
		w.angle=w.yaw+PI
	packs+=1
	pack_state={"locked":0.,"charge":0.,"time":0.,"wait":rng.randf_range(cfg.hesitate[0],cfg.hesitate[1]),"howl":clock+rng.randf_range(25,45),"warn":0.}
	cue("howl",spawn)
	say("На след вышла стая. Держитесь у огня",4)

func wolves_ai(live,dt):
	var cfg=rules.wolf
	var day=floori((rules.climate.startHour+clock*24./rules.climate.dayLength-12)/24.)
	if night_no!=day:
		night_no=day
		packs=0
		wolf_timer=cfg.firstDelay
	if live.is_empty():
		if env.daylight<0.25 and packs<cfg.maxPacks:
			wolf_timer-=dt
			if wolf_timer<=0:spawn_pack()
		return
	var safe=safe_spot()
	var scent_radius=cfg.scent+(cfg.meatScent if count("raw")+count("meat")>0 else 0)+(cfg.bloodScent if clock<blood_until else 0)
	var close=false
	for w in live:
		var dist=p.distance_to(w.p)
		if dist<scent_radius:pack_state.locked=clock+cfg.lock
		if w.mode=="stalk" and dist<cfg.ring+9:close=true
	if safe:
		pack_state.charge=0.
		pack_state.time=maxf(0,pack_state.time-dt*0.5)
	elif close and pack_state.charge<=clock:
		pack_state.time+=dt
		if pack_state.time>pack_state.wait:
			pack_state.charge=clock+16
			pack_state.time=0.
			pack_state.wait=rng.randf_range(cfg.hesitate[0],cfg.hesitate[1])
			for w in live:w.delay=rng.randf_range(0,1.1)
			cue("growl",live[0].p)
	if clock>=pack_state.howl and env.daylight<0.4:
		pack_state.howl=clock+rng.randf_range(28,50)
		cue("howl",live[0].p)
	var fire=nearest_fire(p,14,true)
	if close and fire!=null and fire.life<28 and clock>pack_state.warn:
		say("Костёр догорает. Волки приближаются")
		pack_state.warn=clock+25
	for w in live:
		w.timer-=dt
		w.delay-=dt
		w.pause-=dt
		w.back-=dt
		var d=p.distance_to(w.p)
		var away=(w.p-p).normalized()
		var old=w.mode
		if env.daylight>0.4 or w.leave>0:
			w.mode="leave"
			w.leave+=dt
			travel(w,w.p+away*30.,5.5,dt)
			if d>85 or w.leave>=70:actors.erase(w)
		elif w.flee>0:
			w.mode="flee"
			w.flee-=dt
			travel(w,w.p+away*15.,cfg.fleeSpeed,dt)
		elif not safe and pack_state.charge>clock and w.delay<=0 and d<50:
			w.mode="attack"
			if old!="attack":w.attack=clock
			if w.back>0:travel(w,w.p+away*6.,3.6,dt)
			else:
				travel(w,p,cfg.run if d>2.4 else 4.2,dt)
				if w.cd<=0 and d<1.55:
					w.cd=cfg.biteCd
					w.back=0.6
					harm(cfg.bite,"Вас загрызла стая")
					cue("bite",w.p)
			if clock-w.attack>14:w.flee=rng.randf_range(1.5,3)
		elif pack_state.locked>clock:
			if d>cfg.ring+9:
				w.mode="close"
				travel(w,p,cfg.approach,dt)
			else:
				w.mode="stalk"
				if old!="stalk":w.angle=angle_to(away)
				if w.pause>0:
					w.yaw=rotate_toward(w.yaw,angle_to(-away),dt*3.)
					w.speed=0.
				else:
					w.angle+=w.dir*dt*0.2
					travel(w,p+face(w.angle)*cfg.ring,cfg.stalk,dt)
					if rng.randf()<dt*0.22:w.pause=rng.randf_range(1,3.2)
		else:
			w.mode="seek"
			if w.timer<=0:
				w.timer=0.5
				w.goal=p
				var best=INF
				for s in scent:
					if s[1]<=w.trail:continue
					var r=w.p.distance_squared_to(s[0])
					if r<3.24:w.trail=s[1]
					elif r<best:
						best=r
						w.goal=s[0]
			travel(w,w.goal+away.orthogonal()*sin(clock*1.7+w.id)*1.2,cfg.trot,dt)

func wildlife(dt):
	if scent.is_empty() or p.distance_squared_to(scent.back()[0])>2.56:scent.append([p,clock])
	while not scent.is_empty() and (scent.size()>240 or clock-scent[0][1]>420):scent.pop_front()
	var live=[]
	var gone=[]
	for w in actors:
		var dist=p.distance_to(w.p)
		if w.hp<=0:
			var elapsed=clock-w.dead_at
			if w.species=="wolf" and elapsed>150:gone.append(w)
			elif (w.species=="bear" and elapsed>rules.bear.respawn and p.distance_to(LAIR)>150) or (w.species=="deer" and w.harvested and clock>w.dead_at+205 and dist>10):
				w.p=w.home
				w.mode="rest"
				w.hp=2 if w.species=="deer" else rules.bear.hp
				w.harvested=false
				w.cd=0
				w.flee=0
			continue
		w.cd=maxf(w.cd-dt,0.)
		w.hurt=maxf(w.hurt-dt,0.)
		match w.species:
			"deer":deer_ai(w,dist,dt)
			"bear":bear_ai(w,dist,dt)
			"wolf":live.append(w)
	for w in gone:actors.erase(w)
	wolves_ai(live,dt)

func body():
	var best=null
	var limit=3.15
	for w in actors:
		if w.hp>0 or w.harvested:continue
		var d=p.distance_to(w.p)
		if d<limit:
			limit=d
			best=w
	return best

func harvest(w):
	if w==null or w.harvested or w.hp>0 or p.distance_to(w.p)>3.15:return
	if not equip("knife"):
		say("Нужен нож. Найдите его в пещере или сделайте в Tab")
		return
	w.harvested=true
	w.dead_at=clock
	stats.harvest+=1
	blood_until=clock+150
	var loot=rules.gear[w.species+"Drops"]
	var i=0
	for k in loot:
		var q=w.p
		for attempt in 14:
			var r=w.p+face(2.1*i+attempt*0.6)*(0.8+0.3*floorf(attempt/5.))
			if clear_ground(r,0.17) and nearest_drop(r,0.5)==null:
				q=r
				break
		drops.append({"id":k,"p":q,"n":int(loot[k])})
		i+=1
	hit_object=null
	swing=0.57
	dirty=true
	say("Добыча лежит на земле. Подберите её клавишей R",4)
	cue("swing")
	changed.emit()

func hurt(w,power):
	if w.hp<=0:return
	w.hp=maxf(0,w.hp-power)
	w.hurt=0.25
	hit_flash=0.32
	cue("hit",w.p)
	if w.hp<=0:
		w.speed=0
		w.dead_at=clock
		stats[{"deer":"kills","bear":"bearKills","wolf":"wolfKills"}[w.species]]+=1
		say("Добыча повержена. Разделайте её ножом",3)
		if w.species=="wolf":
			var alive=false
			for b in actors:
				if b.species=="wolf" and b.hp>0:
					alive=true
					b.flee=rng.randf_range(5,8)
			if not alive:wolf_timer=rules.wolf.lull
	elif w.species=="wolf":
		w.flee=rng.randf_range(3.5,6)
		cue("yelp",w.p)
	elif w.species=="deer":
		w.flee=1.61
		w.yaw=angle_to(w.p-p)
		say("Попадание. Нужна ещё одна стрела")
	else:
		w.mode="chase"
		say("Медведь ранен · Здоровье %d / %d"%[ceili(w.hp),rules.bear.hp])
	dirty=true

func blocked(q,h):
	if h<height(q) or wall(q,0):return true
	for o in around(q,2.2):
		if q.distance_to(o.p)<o.r and h<o.y+o.s*(7. if o.k=="tree" else 0.91):return true
	return false

func aim_y(w):
	return 0.75 if w.species=="wolf" else 1.0

func target():
	if not is_bow():return null
	var best=null
	var rank=INF
	var org=eye()
	for w in actors:
		var dist=p.distance_to(w.p)
		if w.hp<=0 or dist>51 or dist<0.05:continue
		var to=height(w.p)+aim_y(w)
		var aim=Vector2(angle_difference(yaw,angle_to(w.p-p)),pitch-atan2(to-org,dist)).length()
		if aim>clampf(0.65/dist+0.051,0.065,0.21) or aim>=rank:continue
		var clear=true
		var steps=ceili(dist/0.28)
		for j in range(1,steps):
			var t=float(j)/steps
			if blocked(p.lerp(w.p,t),lerpf(org,to,t)):
				clear=false
				break
		if clear:
			rank=aim
			best=w
	return best

func bone_for_shot(w):
	return count("barrows")>0 and (count("arrows")==0 or (w!=null and w.species!="deer"))

func shoot():
	if not is_bow() or shot_cd>0 or lit_timer>0:return
	if count("arrows")+count("barrows")==0:
		say("Нет стрел. Сделайте их в Tab")
		return
	var w=target()
	var speed=42. if hand=="ranger" else 32.
	var bone=bone_for_shot(w)
	var v=face(yaw)*cos(pitch)*speed
	var vy=sin(pitch)*speed
	var y=eye()
	if w!=null:
		var duration=p.distance_to(w.p)/speed
		v=(w.p-p)/duration+face(w.yaw)*w.speed
		vy=(height(w.p)+aim_y(w)-y)/duration+4.905*duration
	update_pack({"barrows":-1} if bone else {"arrows":-1})
	shot_cd=0.72
	arrows.append({"p":p,"y":y,"v":v,"vy":vy,"power":(2 if hand=="ranger" else 1)+int(bone),"age":0.0,"bone":bone})
	cue("bow")

func arrow_step(dt):
	shot_cd=maxf(0,shot_cd-dt)
	for a in arrows.duplicate():
		var n=maxi(1,ceili(dt*Vector2(a.v.length(),a.vy).length()/0.16))
		var t=dt/n
		for step in n:
			a.p+=a.v*t
			a.y+=a.vy*t-4.905*t*t
			a.vy-=9.81*t
			a.age+=t
			if a.age>3 or blocked(a.p,a.y):
				say("Промах",1.3)
				arrows.erase(a)
				break
			var struck=false
			for w in actors:
				if w.hp<=0 or w.p.distance_squared_to(a.p)>1.21:continue
				var radius={"deer":0.57,"wolf":0.6,"bear":1.0}[w.species]
				if w.p.distance_squared_to(a.p)+pow(a.y-height(w.p)-aim_y(w),2)<radius*radius:
					hurt(w,a.power)
					arrows.erase(a)
					struck=true
					break
			if struck:break

