extends Node
const Land=preload("res://scripts/land.gd")
const SIZES={
	"step":1,"snow":5,"crunch":8,"stonefoot":6,"grit":4,"snap":2,"chop":5,"stone":4,"swing":4,
	"bite":3,"swipe":3,"yelp":3,"growl":3,"roar":3,"howl":1,"snort":2,"call":3,
	"raven":3,"breath":4,"bough":3,"bird":3,"ice":3,"owl":2,"gust":2,"drip":3
}
const SINGLE=["ui","eat","drink","bow","craft","match","wood","lit","cook","death","hit","bag","pickup","draw","ore","twig"]
const WILDLIFE=["growl","roar","howl","yelp","bite","swipe","snort","call","paws","hooves","bearstep"]
const FOREST=["raven","bough","bird","ice","owl","gust","drip","twig"]
const ENVIRONMENT=["wind","lake","flames","hollow"]
const GAINS={
	"step":.61,"snow":.48,"crunch":.43,"stonefoot":.42,"grit":.38,"swing":.23,"ui":.18,
	"chop":.46,"wood":.43,"stone":.38,"snap":.56,"howl":.235,"growl":.46,"roar":.55,
	"yelp":.21,"bite":.46,"swipe":.51,"raven":.23,"bough":.235,"breath":.34,
	"snort":.32,"call":.38,"eat":.31,"drink":.3,"cook":.34,"hit":.46,"bow":.43,
	"bird":.21,"owl":.32,"drip":.18,"ice":.31,"twig":.14,"gust":.116,"bag":.22,
	"pickup":.275,"draw":.18,"ore":.28,"paws":.18,"hooves":.24,"bearstep":.33,
	"match":.5,"lit":.4,"craft":.28,"death":.41
}
const DISTANCE={"howl":82.,"roar":68.,"raven":42.,"call":59.,"bough":29.,"ice":33.,"owl":54.,"bird":31.,"paws":8.,"hooves":11.,"bearstep":12.,"hit":38.,"growl":24.}
const FOOTFALL={"wolf":"paws","deer":"hooves","bear":"bearstep"}
const DRY=["step","hit","howl","flames"]
var clips={}
var loops={}
var music:AudioStreamPlayer
var emitters=[]
var index=0
var enabled=true
var level=.72
var position=Vector2.ZERO
var last={}
var indoors=false
var distant=7.
var breathing=0.
var wild_sound=6.
var last_clock=0.
var last_world=0
var filters=[]
var values={"wind":.0,"lake":.0,"flames":.0,"hollow":.0}
var ratio={"NH_Forest":.85,"NH_Fauna":.91,"NH_Action":.86,"NH_Music":.30}
var seasonal=11.
var drops=2.
var ice_time=5.
var gust_time=26.
var paws={}
var score_gain=0.
var alert_time=0.
var danger=false
var step_count=0
var alternator=0
var rng=RandomNumberGenerator.new()

func make_bus(bus):
	if AudioServer.get_bus_index(bus)>=0:return
	AudioServer.add_bus()
	var ix=AudioServer.bus_count-1
	AudioServer.set_bus_name(ix,bus)
	AudioServer.set_bus_send(ix,"Master")

func channel(path,bus):
	var a=AudioStreamPlayer.new()
	a.stream=load("res://assets/audio/"+path)
	if a.stream is AudioStreamWAV:
		a.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		a.stream.loop_begin=0
		a.stream.loop_end=roundi(a.stream.get_length()*a.stream.mix_rate)
	else:a.stream.loop=true
	a.bus=bus
	a.volume_db=-80.
	add_child(a)
	a.play()
	return a

func build():
	rng.randomize()
	for bus in ratio:make_bus(bus)
	# Only non-supplied gear and stone sounds enter the cave reverb bus.
	make_bus("NH_Stone")
	var ix=AudioServer.get_bus_index("NH_Stone")
	AudioServer.set_bus_send(ix,"NH_Action")
	if AudioServer.get_bus_effect_count(ix)==0:
		var fx=AudioEffectReverb.new()
		fx.room_size=.69
		fx.damping=.71
		fx.predelay_msec=32.
		fx.wet=.0
		fx.dry=1.
		AudioServer.add_bus_effect(ix,fx)
	filters=[AudioServer.get_bus_effect(ix,0)]
	filters[0].wet=0.
	for id in SINGLE:
		clips[id]=[load("res://assets/audio/"+id+".wav")]
	for id in SIZES:
		clips[id]=[]
		for j in SIZES[id]:
			clips[id].append(load("res://assets/audio/"+id+str(j)+".wav"))
	for id in ENVIRONMENT:
		loops[id]=channel(id+(".wav" if id=="flames" else ".ogg"),"NH_Forest")
	music=channel("first_light.ogg","NH_Music")
	for i in 24:
		var a=AudioStreamPlayer3D.new()
		a.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		a.max_distance=0
		a.panning_strength=.87
		add_child(a)
		emitters.append(a)

func db(x):
	return linear_to_db(maxf(.00001,x))

func levels(ambient,animals,actions,score=.30):
	ratio={"NH_Forest":ambient,"NH_Fauna":animals,"NH_Action":actions,"NH_Music":score}
	for bus in ratio:
		var ix=AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(ix,db(level*ratio[bus]))
		AudioServer.set_bus_mute(ix,not enabled or level==0 or ratio[bus]==0)

func choose(id):
	var pool=clips[id]
	var slot=0
	if pool.size()>1:
		slot=rng.randi_range(0,pool.size()-1)
		if last.get(id,-1)==slot:slot=(slot+1+rng.randi_range(0,pool.size()-2))%pool.size()
	last[id]=slot
	return pool[slot]

func route(id):
	if id in WILDLIFE:return "NH_Fauna"
	if id in FOREST:return "NH_Forest"
	if indoors and id in ["stonefoot","grit","ore","stone","swing","bow","draw","pickup","breath"]:return "NH_Stone"
	return "NH_Action"

func play(id,source=null):
	if not enabled:return
	if id in ["step","run","landing"]:
		var outdoor=id
		step_count+=1
		if indoors:id="grit" if step_count%4==0 else "stonefoot"
		elif outdoor=="landing" or step_count%2==1:id="step"
		else:id="crunch" if outdoor=="run" else "snow"
	var key="crunch" if id in ["paws","hooves","bearstep"] else id
	if not clips.has(key):return
	var sample=choose(key)
	var gain=GAINS.get(id,.36)
	var pitch=1.
	if id in ["paws","hooves","bearstep"]:
		pitch={"paws":1.12,"hooves":.94,"bearstep":.74}[id]
	if id in ["howl","roar","bite","swipe","growl"]:alert_time=maxf(alert_time,4.6)
	var bus=route(id)
	if source==null:
		var a=AudioStreamPlayer.new()
		a.stream=sample
		a.bus=bus
		a.volume_db=db(gain)
		a.pitch_scale=pitch
		add_child(a)
		a.finished.connect(a.queue_free)
		a.play()
	else:
		var a=emitters[index]
		index=(index+1)%emitters.size()
		a.stop()
		var height=5.2 if id in ["raven","bough","bird","owl"] else (.13 if id in ["paws","hooves","bearstep","ice","twig","drip"] else 1.)
		a.position=Land.pos(source,Land.height(source)+height)
		a.stream=sample
		a.bus=bus
		a.pitch_scale=pitch
		a.attenuation_filter_db=0. if id in DRY else -12.
		a.set_meta("at",source)
		a.set_meta("gain",gain)
		a.set_meta("event",id)
		a.set_meta("reach",DISTANCE.get(id,14.))
		remix(a)
		a.play()

func remix(a):
	var k=maxf(0.,position.distance_to(a.get_meta("at"))-2.)/a.get_meta("reach")
	a.volume_db=db(a.get_meta("gain")/(1.+k*k))
	if a.get_meta("event") in DRY:a.attenuation_filter_cutoff_hz=20500.
	else:a.attenuation_filter_cutoff_hz=lerpf(17500.,2250.,smoothstep(.0,2.4,k))

func forest_sounds(sim,dt,shore):
	var angle=rng.randf_range(0.,TAU)
	if indoors:
		drops-=dt
		if drops<=0:
			play("drip",position+Land.face(angle)*rng.randf_range(2.,6.))
			drops=rng.randf_range(5.5,12.)
		return
	distant-=dt
	seasonal-=dt
	gust_time-=dt
	if shore>.28:
		ice_time-=dt
		if ice_time<=0:
			ice_time=rng.randf_range(22.,44.)
			play("ice",position.lerp(Land.LAKE,.27))
	if distant<=0:
		distant=rng.randf_range(17.,31.)
		play("bough" if rng.randf()<.76 else "twig",position+Land.face(angle)*rng.randf_range(8.,23.))
	if seasonal<=0:
		seasonal=rng.randf_range(23.,44.)
		var id="owl" if sim.env.night else ("raven" if alternator%2 else "bird")
		alternator+=1
		play(id,position+Land.face(angle)*rng.randf_range(15.,35.))
	if gust_time<=0:
		gust_time=rng.randf_range(42.,79.)
		play("gust",position+Land.face(angle)*8.)

func track_animals(sim,dt):
	wild_sound-=dt
	var closest=null
	var best=21.
	var moving={}
	var played=0
	danger=alert_time>0
	for w in sim.actors:
		if w.hp<=0:continue
		var d=position.distance_to(w.p)
		if d>43.:continue
		if w.species!="deer" and (d<19. or w.mode in ["attack","chase","swipe"]):danger=true
		if d<best:
			closest=w
			best=d
		if w.speed<=.16 or d>21.:continue
		var next=paws.get(w.id,rng.randf_range(.04,.31))-dt
		if next<=0 and played<2:
			play(FOOTFALL[w.species],w.p)
			next=clampf((2.1 if w.species=="bear" else 1.58)/w.speed,.24,.68)*rng.randf_range(.9,1.08)
			played+=1
		moving[w.id]=next
	paws=moving
	if wild_sound<=0 and closest!=null:
		wild_sound=rng.randf_range(11.,20.)
		var w=closest
		if w.species=="deer":play("snort" if rng.randf()<.72 else "call",w.p)
		elif w.species=="wolf" and w.mode=="stalk":play("growl",w.p)
		elif w.species=="bear" and w.mode=="chase":play("roar",w.p)

func reset_space():
	for a in emitters:a.stop()
	paws.clear()
	danger=false
	alert_time=0.
	step_count=0
	drops=2.2
	ice_time=5.2
	distant=8.
	seasonal=12.
	wild_sound=8.
	gust_time=26.
	breathing=0.

func mix_scene(sim,paused,screen="play"):
	position=sim.p
	if last_world!=sim.get_instance_id():
		last_world=sim.get_instance_id()
		reset_space()
		last_clock=sim.clock
	var dt=clampf(sim.clock-last_clock,0.,.1)
	last_clock=sim.clock
	var rt=clampf(get_process_delta_time(),.001,.12)
	var quiet=.15 if paused else 1.
	var near=sim.nearest_fire(position,18,true)
	var shore=1.-smoothstep(.1,17.,sim.edge(position))
	var enclosed=sim.inside(position)
	if indoors!=enclosed:
		indoors=enclosed
		for fx in filters:fx.wet=.235 if indoors else 0.
		drops=1.5
		for a in emitters:
			if a.playing and a.get_meta("event") in FOREST:a.stop()
	var fire=0.
	if near!=null:
		fire=1.02/(1.+.054*position.distance_squared_to(near.p))
		fire*=.55+.45*smoothstep(0.,22.,near.life)
	var goals={
		"wind":.026 if indoors else (.174+.062*(1.-sim.env.daylight))*(1.-.37*fire-.20*shore),
		"lake":shore*(.23 if screen=="menu" else .45),"hollow":.55 if indoors else .0,"flames":fire
	}
	for id in ENVIRONMENT:
		values[id]=lerpf(values[id],goals[id]*quiet,1.-exp(-4.6*rt))
		loops[id].volume_db=db(values[id])
	for a in emitters:
		if a.playing:remix(a)
	alert_time=maxf(0.,alert_time-rt)
	if not paused and dt>0 and enabled:
		if screen=="play":
			forest_sounds(sim,dt,shore)
			if not indoors:track_animals(sim,dt)
			else:danger=false
			breathing-=dt
			if breathing<=0 and (sim.hero.stamina<40 or sim.hero.heat<20):
				play("breath")
				breathing=rng.randf_range(1.7,2.75)
		elif screen=="gallery":
			if indoors or shore>.28 or seasonal<=0:forest_sounds(sim,dt,shore)
			elif sim.actors.size()==0 and near==null:seasonal-=dt
	var goal=.43
	if screen=="menu":goal=.62
	elif screen=="settings":goal=.52
	elif paused:goal=.19
	elif danger or alert_time>0:goal=.09
	elif indoors:goal=.25
	elif screen=="gallery":goal=.32
	elif fire>.28:goal=.38
	score_gain=lerpf(score_gain,goal,1.-exp(-rt*(3.25 if goal<score_gain else .8)))
	music.volume_db=db(score_gain)
