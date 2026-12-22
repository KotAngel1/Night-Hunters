extends "res://scripts/land.gd"
signal sound(cue,origin)
signal changed
const FULL="Рюкзак полон. Освободите ячейку в Tab."
var p := Vector2.ZERO
var yaw := 0.0
var pitch := -0.075
var jump := 0.0
var hero := {"hp":100.0,"heat":72.0,"food":72.0,"water":66.0,"stamina":100.0}
var pack := {"axe":1,"meat":4,"matches":1}
var capacity := 10
var hand := "axe"
var gender := "male"
var sips := 0
var drops := []
var chest := {"ranger":1,"knife":1,"arrows":8,"at":0.0}
var stats := {"cooked":0,"ate":0,"drank":0,"kills":0,"wolfKills":0,"bearKills":0,"lit":0,"warmed":false,"harvest":0,"made":{},"distance":0.0}
var message := ""
var message_time := 0.0
var lit_timer := 0.0
var swing := 0.0
var hit_object = null
var death := ""
var damage_flash := 0.0
var hit_flash := 0.0
var dirty := false

func cue(key,source=null):
	sound.emit(key,source)

func say(text,seconds=2.7):
	message=text
	message_time=seconds

func item(id):
	return rules.items[id][0]

func count(id):
	return int(pack.get(id,0))

func pick_level(id):
	return {"pick":1,"heavy":2,"steel":3}.get(id,0)

func pick():
	for k in ["steel","heavy","pick"]:
		if count(k):return k
	return ""

func bow():
	return "ranger" if count("ranger") else ("bow" if count("bow") else "")

func is_bow():
	return hand in ["bow","ranger"]

func tool(id):
	return rules.items.has(id) and rules.items[id].size()>2

func update_pack(delta,commit=true):
	var new_pack=pack.duplicate()
	for k in delta:
		if not rules.items.has(k):return "Неизвестный предмет"
		var n=count(k)+int(delta[k])
		if n<0:return "Не хватает ресурсов"
		if n>1 and (tool(k) or k=="skin"):return "Уже в рюкзаке"
		if n==0:new_pack.erase(k)
		else:new_pack[k]=n
	if new_pack.size()>capacity:return FULL
	if commit:
		pack=new_pack
		if not count(hand):hand="axe"
		dirty=true
	return ""

func recipe(r,commit=false):
	if lit_timer>0:return "Подождите окончания розжига"
	if r.has("up") and capacity>=int(rules.gear.bagTiers[int(r.up)]):return "Рюкзак уже улучшен"
	if (tool(r.id) or r.id=="skin") and count(r.id):return "Уже в рюкзаке"
	if r.id in ["pick","heavy"] and pick_level(pick())>pick_level(r.id):return "Есть кирка лучше"
	var delta={}
	for k in r.cost:delta[k]=-int(r.cost[k])
	if not r.has("up"):delta[r.id]=int(r.get("n",1))
	var problem=update_pack(delta,commit)
	if commit and problem=="":
		if r.has("up"):capacity=int(rules.gear.bagTiers[int(r.up)])
		elif tool(r.id):equip(r.id)
		stats.made[r.id]=int(stats.made.get(r.id,0))+int(r.get("n",1))
		cue("craft")
		say("Готово · "+item(r.id))
		changed.emit()
	return problem

func craft(id):
	for r in rules.recipes:
		if r.id==id:
			var err=recipe(r,true)
			if not err.is_empty():say(err)
			return err
	return "Рецепт неизвестен"

func equip(id):
	if count(id) and tool(id) and lit_timer<=0:
		if hand!=id:
			hand=id
			hit_object=null
			swing=0
			cue("draw")
			dirty=true
		return true
	return false

func quick(slot):
	var id=["","axe","meat",pick(),bow(),"knife"][slot]
	if slot==2:eat()
	elif not equip(id):say("Сначала найдите или сделайте инструмент")

func drop_item(id):
	if not count(id) or id=="axe" or lit_timer>0:return
	var amount=count(id)
	var q=p
	for off in [0,0.45,-0.45,1.3,-1.3,PI]:
		var target=p+face(yaw+off)*0.93
		if clear_ground(target,0.17) and nearest_drop(target,0.48)==null:
			q=target
			break
	var d={"id":id,"n":amount,"p":q}
	if id=="skin":
		d.sips=sips
		sips=0
	update_pack({id:-amount})
	drops.append(d)
	say("На земле · "+item(id)+"   [R] Подобрать")
	cue("pickup")
	changed.emit()

func nearest_drop(q,rad=2.55):
	var best=null
	for d in drops:
		var dist=q.distance_to(d.p)
		if dist<rad:
			best=d
			rad=dist
	return best

func pickup():
	var d=nearest_drop(p)
	if d==null:
		say("Рядом нет добычи")
		return
	var err=update_pack({d.id:d.n})
	if err!="":
		say(err)
		return
	if d.id=="skin":sips=int(d.get("sips",0))
	drops.erase(d)
	say("Подобрано · %s × %d"%[item(d.id),d.n])
	cue("pickup")
	changed.emit()

func chest_ready():
	for k in ["ranger","knife","arrows"]:
		if chest[k]>0 and (not tool(k) or not count(k)):return true
	return false

func take_cache():
	var got=[]
	for k in ["ranger","knife","arrows"]:
		if chest[k] and update_pack({k:chest[k]})=="":
			got.append(item(k))
			chest[k]=0
	if not got.is_empty():
		chest.at=clock+300
		say("Найдено · "+", ".join(got))
		cue("craft")
		changed.emit()
	else:say(FULL if chest_ready() else "Сундук пуст")

func eat():
	if not count("meat"):say("Мясо закончилось")
	elif hero.food>=99:say("Вы сыты")
	else:
		update_pack({"meat":-1})
		hero.food=minf(100,hero.food+39)
		stats.ate+=1
		cue("eat")
		say("Вы съели жареную оленину")

func drink():
	if not near_water(p):return
	hero.water=100.
	stats.drank+=1
	cue("drink")
	dirty=true
	if count("skin"):
		sips=int(rules.gear.sips)
		say("Вы напились и наполнили бурдюк")
	else:say("Вы утолили жажду")

func sip():
	if not count("skin"):say("Бурдюк можно сделать из двух оленьих шкур")
	elif not sips:say("Наполните бурдюк у озера")
	elif hero.water>=99:say("Вы не хотите пить")
	else:
		sips-=1
		hero.water=minf(100,hero.water+rules.gear.sip)
		stats.drank+=1
		dirty=true
		cue("drink")
		say("В бурдюке осталось глотков · "+str(sips))

func cook():
	if count("raw")==0:say("Нет сырой оленины")
	elif nearest_fire(p,2.85,true)==null:say("Подойдите к горящему костру")
	else:
		var err=update_pack({"raw":-1,"meat":1})
		if err!="":say(err)
		else:
			stats.cooked+=1
			say("Оленина поджарена")
			cue("cook")

func harm(amount,reason):
	if death!="":return
	hero.hp=maxf(0,hero.hp-amount)
	if amount>=1:damage_flash=0.34
	if hero.hp<=0:
		death=reason
		dirty=true
		cue("death")

func eye():
	return height(p)+1.66+jump

func look(q,y):
	yaw=angle_to(q-p)
	pitch=clampf(atan2(y-eye(),p.distance_to(q)),-1.36,1.32)

