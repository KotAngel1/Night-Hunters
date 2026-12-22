extends RefCounted
# Simulation uses the original (east, north) in metres. Only drawing flips north to -Z.
const SOUTH = Vector2(0,-52)
const LAIR = Vector2(90,410)
const MINE = Vector2(90,436)
const LAKE = Vector2(7,43)
const CACHE = Vector2(-1.85,-60.5)
const MAP_SIZE = 500.0
const SECTOR = 32
var world = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
var rules = JSON.parse_string(FileAccess.get_file_as_string("res://assets/balance.json"))
var cells := {}
var veins := []
var cut := {}
var fires := []
var cooldown := {}
var notches := {}
var clock := 0.0

func _init():
	var records=JSON.parse_string(FileAccess.get_file_as_string("res://assets/forest.json"))
	for key in records:
		var pair=key.split(",")
		var arr=[]
		for r in records[key]:
			arr.append({"k":r[0],"v":int(r[1]),"id":str(int(r[2])),"p":Vector2(r[3],r[4]),"y":r[5],"s":r[6],"r":r[7]})
		cells[Vector2i(int(pair[0]),int(pair[1]))]=arr
	for v in world.veins:
		v.p=Vector2(v.x,v.z)
		v.s=1.0
		veins.append(v)

static func pos(p:Vector2,h:float) -> Vector3:
	return Vector3(p.x,h,-p.y)

static func face(a:float) -> Vector2:
	return Vector2(sin(a),cos(a))

static func angle_to(v:Vector2) -> float:
	return atan2(v.x,v.y)

static func cell(p:Vector2) -> Vector2i:
	return Vector2i(floori(p.x/SECTOR),floori(p.y/SECTOR))

static func edge(p:Vector2) -> float:
	var x=p.x
	var z=p.y
	return (((p-LAKE)/Vector2(42,29)).length()-1.0)*29.0+0.96*sin(x*0.32+z*0.15)+0.48*cos(z*0.65-x*0.32)+0.49*sin(0.67*x+0.12*z)

static func height(p:Vector2) -> float:
	var x=p.x
	var z=p.y
	var d=edge(p)
	var snow=0.135*sin(0.46*x+0.57*z)*sin(z*0.34-0.26*x)+0.035*sin(0.9*x-0.51*z)+0.115*sin(0.24*z-0.26*x)
	var hills=8+4.4*cos(0.032*x+0.031*z)+2.8*sin(0.049*z-0.032*x)+2.6*sin(0.074*x+0.042*z)+0.6*cos(0.165*z+0.05*x)+0.47*sin(0.084*x-0.19*z)
	var h=clampf(d*0.155,-2.5,2.25)+smoothstep(15.,88.,d)*hills+snow*clampf((d+1.)/6.,0.,1.)+maxf(0,maxf(absf(x),absf(z))-474)*0.45
	if z < -31 and z > -97 and absf(x)<32:
		h=lerpf(h,7,smoothstep(0,16,32-absf(x))*smoothstep(31,48,-z)*smoothstep(-97,-82,z))
	if z>415 and z<481 and absf(x-90)<32:
		h=lerpf(h,7,smoothstep(0,16,32-absf(x-90))*smoothstep(415,432,z)*smoothstep(0,15,481-z))
	return h

static func near_water(p:Vector2) -> bool:
	return edge(p)<2.7 and height(p)<0.62

func width_at(d):
	var a=world.arch
	for i in range(1,a.size()):
		if d<=a[i][0]:
			return lerpf(a[i-1][1],a[i][1],clampf(inverse_lerp(a[i-1][0],a[i][0],d),0,1))
	return 0.

func inside(p:Vector2) -> bool:
	var d=-52-p.y
	if d>=0 and d<=21.5 and absf(p.x)<=width_at(d):return true
	d=p.y-436
	return d>=0 and d<=21.5 and absf(p.x-90)<=width_at(d)

func wall(p:Vector2,pad:float=0.26) -> bool:
	for i in 2:
		var d=-52-p.y if i==0 else p.y-436
		var lateral=absf(p.x) if i==0 else absf(p.x-90)
		if d>=-pad and d<=26+pad and lateral<=14+pad and (d>21.5-pad or lateral>width_at(d)-pad-0.29):return true
	return false

func around(p:Vector2,r:float) -> Array:
	var a=cell(p-Vector2.ONE*r)
	var b=cell(p+Vector2.ONE*r)
	var result=[]
	for i in range(a.x,b.x+1):
		for j in range(a.y,b.y+1):
			for o in cells.get(Vector2i(i,j),[]):
				if o.r>0 and p.distance_squared_to(o.p)<r*r and not cut.has(o.id):result.append(o)
	return result

func clear_ground(p:Vector2,pad:float=0.26) -> bool:
	if absf(p.x)>MAP_SIZE or absf(p.y)>MAP_SIZE or edge(p)<0.14 or wall(p,pad):return false
	for o in around(p,3.8):
		if p.distance_to(o.p)<o.r+pad:return false
	for f in fires:
		if p.distance_to(f.p)<0.31+pad:return false
	if inside(p):
		if p.distance_to(CACHE)<1+pad:return false
		for v in veins:
			if p.distance_to(v.p)<0.63+pad:return false
	return true

func nearest_fire(p:Vector2,r:float=2000.,burning:bool=false):
	var best=null
	for f in fires:
		if burning and f.life<=0:continue
		var d=p.distance_to(f.p)
		if d<=r:
			r=d
			best=f
	return best

func depleted(o):
	return cooldown.get(o.id,0)>clock

