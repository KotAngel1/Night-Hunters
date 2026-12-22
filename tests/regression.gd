extends SceneTree
# Edge cases. Use a private save slot so this test never edits a player's expedition.
const Session=preload("res://scripts/survival.gd")
const PATH="user://nh_08_regression.save"
var total=0
var bad=0

func check(passed,msg):
	total+=1
	if not passed:
		bad+=1
		printerr("FAIL  ",msg)

func clear():
	for file in [PATH,PATH+".bak",PATH+".tmp"]:
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)

func _initialize():
	clear()
	var s=Session.new()
	s.start()
	var n=0
	for k in s.cells:n+=s.cells[k].size()
	check(n==27561 and s.world.seed==193357,"map population")
	check(not s.clear_ground(Vector2(501,0)) and not s.clear_ground(s.LAKE),"water and perimeter")
	check(s.env.temp==-20. and s.climate(650).temp==-35. and s.climate(1200).hour==s.env.hour,"day cycle")
	var max_size=s.capacity
	s.update_pack({"wood":13,"stone":12,"sulfur":2,"hide":2,"bone":1,"iron":3,"raw":1})
	var full=s.pack.duplicate()
	check(s.pack.size()==max_size and s.craft("bow")==s.FULL and full==s.pack,"failed craft is atomic")
	check(s.craft("matches")=="" and s.pack.size()==10 and s.count("matches")==5,"stacking at limit")
	s.drop_item("iron")
	check(s.count("iron")==0 and s.drops.size()==1,"drop stack")
	check(s.craft("bow")=="" and s.hand=="bow","bow recipe")
	var after=s.pack.duplicate()
	s.pickup()
	check(s.drops.size()==1 and after==s.pack,"full inventory does not destroy loot")
	s.drop_item("bow")
	check(s.hand=="axe","fallback tool")
	s.drop_item("axe")
	check(s.count("axe")==1,"starter axe")
	s.capacity=40
	s.p=s.drops[0].p
	s.pickup()
	check(s.count("iron")==3 and s.drops.size()==1,"pickup entire stack")
	check(s.craft("arrows")=="" and s.count("arrows")==6,"stone arrow yield")
	check(s.craft("knife")=="" and s.count("knife")==1,"knife")
	check(s.craft("pick")=="" and s.craft("heavy")=="" and not s.count("pick") and s.hand=="heavy","heavy pick")
	var copper=null
	var iron=null
	for v in s.veins:
		if v.k=="copper":copper=v
		if v.k=="iron":iron=v
	s.p=copper.p+Vector2(1.3,0)
	s.use_hand(copper)
	check(s.swing==0 and not s.count("copper"),"requires steel")
	s.p=iron.p+Vector2(1.3,0)
	s.resolve_hit(iron)
	check(s.count("iron")==4 and s.depleted(iron),"iron mining")
	s.resolve_hit(iron)
	check(s.count("iron")==4,"ore cooldown")
	s.p=copper.p+Vector2(1.3,0)
	s.craft("steel")
	s.resolve_hit(copper)
	check(s.count("copper")==2,"steel pick and copper")
	s.clock+=s.rules.gear.oreRespawn+1
	check(not s.depleted(iron) and not s.depleted(copper),"ore recovery")
	s.p=Vector2.ZERO
	s.wood_fire()
	s.interact()
	for i in 80:s.tick(0.025)
	var before=s.fires[0].life
	s.wood_fire()
	check(is_equal_approx(s.fires[0].life,before+60),"fuel")
	s.clock=653.
	s.env=s.climate(s.clock)
	s.spawn_pack()
	for w in s.actors:
		if w.species=="wolf":
			w.p=s.p+Vector2(1,1)
			w.mode="attack"
	for i in 100:s.tick(0.025)
	check(s.safe_spot() and s.hero.hp==100,"wolves fear fire")
	s.marker=Vector2(73,-10)
	var saved=s.save_run(PATH)
	s.marker=Vector2(40,70)
	check(saved and s.save_run(PATH),"two save generations")
	var f=FileAccess.open(PATH,FileAccess.WRITE)
	f.store_string("bad")
	f.close()
	var t=Session.new()
	check(t.load_run(PATH) and t.marker==Vector2(73,-10) and t.actors.size()==s.actors.size(),"recover backup")
	var legacy=FileAccess.open(PATH+".bak",FileAccess.READ)
	var old=legacy.get_var(false)
	legacy.close()
	clear()
	old.erase("gender")
	old.schema=8
	var prior=FileAccess.open(PATH,FileAccess.WRITE)
	prior.store_var(old,false)
	prior.close()
	t.gender="female"
	check(t.load_run(PATH) and t.gender=="male" and t.pack==s.pack and t.capacity==s.capacity and t.marker==Vector2(73,-10),"schema 8 conversion")
	old.schema=9
	old.gender="invalid"
	prior=FileAccess.open(PATH,FileAccess.WRITE)
	prior.store_var(old,false)
	prior.close()
	check(not t.load_run(PATH),"invalid character rejected")
	clear()
	print("NH REGRESSION ",total-bad,"/",total)
	quit(1 if bad else 0)

