"""Handcrafted gear, clothes, firewood and cave works for Still Lake."""
from mesh import *
def rx(t):return np.array([[1.,0,0],[0,cos(t),sin(t)],[0,-sin(t),cos(t)]])
def ry(t):return np.array([[cos(t),0,sin(t)],[0,1,0],[-sin(t),0,cos(t)]])
def rz(t):return np.array([[cos(t),-sin(t),0],[sin(t),cos(t),0],[0,0,1.]])
def join(m,other,offset=V(0,0,0),R=np.eye(3),s=1):
 a,f=other.arrays()
 a[:,:3]=offset+s*(a[:,:3]@R.T)
 a[:,3:6]=norm(a[:,3:6]@R.T)
 m.parts.append([a,f])
def box(m,p,r,c,bevel=.13,R=np.eye(3)):
 # Superelliptic cross-sections with continuous edges and bevel highlights.
 q=V(*r);p=V(*p);a=[];f=[];normals=[]
 for side in (-1,1):
  for axis in range(3):
   u,v=(axis+1)%3,(axis+2)%3
   k=len(a)
   for i,x in enumerate([-1.,bevel-1,1.-bevel,1.]):
    for j,y in enumerate([-1.,bevel-1,1.-bevel,1.]):
     z=np.empty(3);z[axis]=side;z[u]=x;z[v]=y
     mid=np.clip(z,-1+bevel,1-bevel)
     w=norm(z-mid)
     a.append(p+R@((mid+w*bevel)*q));normals.append(R@w)
     if i and j:
      b=k+4*i+j
      f.extend([(b-5,b-1,b),(b-5,b,b-4)] if side>0 else [(b-5,b,b-1),(b-5,b-4,b)])
 m.add(a,f,c,normals)
def hoop(m,p,axis,r,thick,c,flat=1):
 a,b=basis(norm(axis))
 pts=[p+r*(cos(t)*a+sin(t)*flat*b) for t in np.linspace(0,2*pi,23)]
 m.sweep(pts,thick,c,6,caps=False)
def tube(m,a,b,r,c,steps=12,r2=None,flat=1.):
 m.sweep([a,b],[r,r if r2 is None else r2],c,steps,flat=flat)
ash='995426';wood='643620';strap='44291c';hide='70472b';steel='727d82';iron='39404a';brass='ba8650';silver='c7cace';seam='c6b28a';black='221e1e'
def glove(m,o,female=False):
 # Stitched winter gauntlet and individually curled fingers.
 fabric=['331b2a','55303c','763845','37222b'] if female else ['172236','26344b','34445c','20293a']
 m.sweep([o+V(.213,-.263,-.457),o+V(.138,-.176,-.275),o+V(.086,-.094,-.138),o+V(.057,-.038,-.051)],[.108,.104,.096,.073],fabric,24)
 axis=norm(V(.36,-.54,-1.))
 a=o+V(.086,-.094,-.138)
 if female:
  tube(m,a+axis*.012,a+axis*.182,.099,'462827',22,.11)
  for l in [.02,.032,.087,.164,.179]:
   tube(m,a+axis*l,a+axis*(l+.007),.102+.06*l,'a87445' if l!=.087 else '885640',22)
  for l in [.046,.074,.102,.13,.158]:
   m.ball(a+axis*l+norm(V(.33,1.,-.42))*(.099+.06*l),V(.007,.007,.007),brass,12,8)
 else:
  for l in [.074,.165,.247]:
   tube(m,a+axis*l,a+axis*(l+.022),.106+l*.031,'202c3e',24,.11+l*.025)
   tube(m,a+axis*(l+.01),a+axis*(l+.014),.11+l*.031,'496079',24)
 for i in range(6):
  a=o+V(.081,-.096,-.138)+V(-.004,.006,.008)*i
  tube(m,a,a+V(-.005,.007,.01),.086-i*.001,'483a30' if i%2 else '4e4236',16)
 m.ball(o+V(.044,-.006,-.022),V(.059,.092,.069),'4c3121',18,12,rot=.1)
 for i in range(4):
  y=.056-i*.035
  m.sweep([o+V(.064,y,-.021),o+V(.048,y,.033),o+V(.003,y,.054),o+V(-.035,y,.036),o+V(-.041,y,.004)],[.022,.023,.021,.018,.012],['55361f','67462b','754c2a','543620','39251b'],11)
  tube(m,o+V(.055,y,.032),o+V(.019,y,.051),.0032,'92704a',7)
 m.sweep([o+V(.049,-.003,-.06),o+V(.018,.056,-.052),o+V(-.015,.082,-.029),o+V(-.035,.069,-.01)],[.037,.028,.024,.016],['492f1f','80573c','805034','614329'],13)
 box(m,o+V(.085,.006,-.025),V(.014,.054,.047),'68492e',.38)
 for i in range(11):
  y=-.034+i*.009
  tube(m,o+V(.098,y,-.063),o+V(.098,y+.004,-.063),.0014,'ae885a',4)
def head(m,stages):
 # Profiles at successive distances from the haft.
 last=None
 for z,y,l,h,r,t in stages:
  corners=np.array([[r*.67,y+h,z],[r,y+.72*h,z],[r,y-.7*l,z],[r*.67,y-l,z],[-r*.67,y-l,z],[-r,y-.7*l,z],[-r,y+.72*h,z],[-r*.67,y+h,z]])
  if last is not None:
   for j in range(8):
    k=(j+1)%8
    m.add([last[j],last[k],corners[j],corners[k]],[(0,1,2),(2,1,3)],rgb(t)*[.88,.97,.72,.56,.67,.91,.84,1][j])
  else:m.add(corners,[(0,i,i+1) for i in range(1,7)],iron)
  last=corners
 m.add(last,[(0,i+1,i) for i in range(1,7)],silver)
def tool(kind):
 m=Mesh();knife=kind=='knife'
 if kind in ['bow','ranger']:
  rich=kind=='ranger'
  for s in [-1,1]:
   p=[V(0,.039*s,0),V(0,.221*s,.016),V(0,.35*s,-.011),V(0,.593*s,-.147),V(0,.715*s,-.244),V(0,.774*s,-.233),V(0,.828*s,-.186)]
   if not rich:p=[p[0],p[1],p[2],p[3],p[4]]
   m.sweep(p,[.022,.022,.019,.016,.012,.011,.007][:len(p)],['66381b','794225','ac6538','7e4024','532f22','bb8746','2c2d2e'][:len(p)],13,up=X,flat=.67)
   m.sweep([w+Z*.009 for w in p],.0042,'e0b577',6,flat=.45)
   for j in range(5):tube(m,p[1]+Y*(s*.012*j),p[1]+Y*(s*.012*j+s*.009),.023,brass if j%3==0 else strap,10,flat=.82)
   tube(m,p[-1],V(0,0,p[-1][2]),.0017,'dbcda8',5)
  tube(m,-.13*Y,.14*Y,.024,hide,14)
  for t in np.linspace(-.13,.13,15):tube(m,Y*t,Y*(t+.012),.0255,strap,14)
  box(m,V(.025,.123,0),V(.022,.006,.02),brass if rich else hide,.24)
  tube(m,Y*.124,Y*.134,.026,'a58c64',16)
  return m
 if knife:
  tube(m,-Y*.136,Y*.105,.028,strap,13)
  for j in range(10):tube(m,Y*(-.119+.022*j),Y*(-.099+.022*j),.029,hide if j%3 else brass,14)
  box(m,V(0,.112,0),V(.031,.01,.063),brass)
  p=[V(0,.122,-.033),V(0,.122,.037),V(0,.356,-.026),V(0,.279,.023)]
  for i in [-1,1]:
   m.add(p+[V(.009*i,.122,-.021),V(.007*i,.263,-.014)],[(0,2,4),(2,5,4),(1,4,5),(1,3,5),(5,3,2)],steel if i==1 else '9caeb6')
   m.sweep([p[1],p[3],p[2]],[.004,.003,.001],silver,6)
  return m
 old=kind=='axe';lo=.237 if old else .29;h=.421 if old else .486
 m.sweep([V(0,-lo,-.032),V(0,-lo+.047,-.021),V(0,.039,.0),V(0,.212,.018),V(0,h,0),V(0,h+.083,0)],[.042,.035,.031,.033,.039,.041],['72401f','894820','ac622c','8d481f','7b4026','a76337'],16,flat=.78,up=Z)
 for j in range(12):
  y=-lo+.024+j*.025
  m.sweep([V(0,y,.102*y),V(.001,y+.021,.102*(y+.021))],[.037,.037],strap if j%2 else '593521',14)
 for y in [-lo+.019,-lo+.317,h-.134,h+.06]:
  tube(m,V(0,y,.089*y if y<.21 else .004),V(0,y+.016,.085*y if y<.21 else .004),.041,brass if kind=='steel' else iron,14)
 if old:
  head(m,[(-.095,h,.051,.056,.043,iron),(-.071,h,.051,.056,.044,'8a8380'),(-.041,h,.06,.053,.041,'554c46'),(.039,h,.058,.056,.044,'413b37'),(.112,h,.084,.061,.029,'514845'),(.182,h,.135,.067,.017,'645e5d'),(.21,h,.151,.067,.009,'aeb3ae'),(.224,h,.151,.06,.002,'e2e4de')])
  for x in [-1,1]:
   for i in range(3):
    q=V(x*.044,h+.023-i*.022,-.012)
    m.ball(q,V(.0027,.0056,.0056),'b69b6b',9,6)
  for i in range(6):
   y=h-.13+i*.012
   tube(m,V(0,y,.01),V(0,y+.009,.01),.039,hide if i%2 else strap,12)
 else:
  w=.237 if kind=='pick' else .309
  for s in [1,-1]:
   metal='827c75' if kind=='pick' else ('596065' if kind=='heavy' else '8799a6')
   length=w*(1 if s==1 else .85)
   head(m,[(0,h,.046,.054,.049,iron),(.084*s,h,.039,.045,.045,metal),(.69*s*length,h-.029,.031,.037,.028,metal),(s*length*.897,h-.062,.022,.023,.016,steel),(s*length,h-.086,.002,.003,.027 if s<0 else .002,silver)])
  for i in range(8):
   y=h-.122+i*.027
   tube(m,V(0,y,.009),V(0,y+.017,.009),.052,brass if kind=='steel' else '835636',10,flat=.91)
 return m

def arrow_model(bone):
 m=Mesh()
 tube(m,-Z*.336,Z*.31,.007,'a76633',12)
 tube(m,-Z*.336,-Z*.32,.008,'442718',12)
 tube(m,Z*.271,Z*.32,.012,strap,10)
 for d in np.arange(.278,.315,.009):tube(m,Z*d,Z*(d+.004),.0123,'bc9055',9)
 tube(m,Z*.314,Z*.39,.029,'e8d2a4' if bone else steel,4,.001,flat=.46)
 for j in range(3):
  t=j*2*pi/3
  v=V(cos(t),sin(t),0)
  feather='276a9e' if bone else 'ac322a'
  m.add([-Z*.318,-Z*.296+v*.025,-Z*.241+v*.018,-Z*.222],[(0,1,2),(0,2,3)],feather if j!=1 else ('74bad1' if bone else 'd5956a'))
  for i in range(6):
   a=.30-i*.010
   tube(m,-Z*(a-.009)+v*.007,-Z*a+v*(.024-i*.0013),.00085,'88cbe2' if bone else 'e18c59',4)
 return m

def back_quiver():
 m=Mesh()
 bot=V(-.095,.94,-.122);tip=V(.191,1.42,-.104)
 axis=norm(tip-bot)
 tube(m,bot,tip,.059,'4e2d22',22,.078)
 for f in [0,.03,.20,.75,.93,.97,1]:
  pt=bot+(tip-bot)*f
  tube(m,pt,pt+axis*(.01 if f in [0,1] else .015),.064+.019*f,brass if f in [0,1] else '2a1c17',22)
 for i in range(5):
  start=tip+V((i-2)*.018,0,.026*(-1)**i)
  v=norm(axis+X*(i-2)*.11)
  end=start+v*(.23+.022*cos(i*8.6))
  tube(m,start-axis*.026,end,.005,'b7783f',8)
  tube(m,end-v*.02,end,.006,'dbc09a',8)
  for side in [-1,1]:
   d=V(v[1],-v[0],.35)*.015*side
   m.add([end-v*.019,end-v*.027+d,end-v*.078+d*.7,end-v*.092],[(0,1,2),(0,2,3)],'ad3532')
 m.save('back_quiver')

def allgear():
 glove_m=Mesh();glove(glove_m,V(0,0,0));glove_m.save('archerGrip')
 glove_f=Mesh();glove(glove_f,V(0,0,0),True)
 gloves={'male':glove_m,'female':glove_f}
 for sex,g in gloves.items():g.save('archerGrip_'+sex)
 for kind in ['axe','pick','heavy','steel','bow','ranger','knife']:
  m=tool(kind);m.save(kind)
  if not kind in ['bow','ranger']:
   h=Mesh();join(h,m);join(h,glove_m);h.save('hand_'+kind)
   for sex,g in gloves.items():
    h=Mesh();join(h,m);join(h,g);h.save('hand_'+kind+'_'+sex)
  h=Mesh()
  align=ry(-1.1)@rz(.12) if kind in ['bow','ranger'] else rz(-2.70)@ry(-1.30)
  join(h,m,V(0,0,0),align,.91)
  h.save('worn_'+kind)
  h=Mesh();join(h,m,V(0,.1,0),rx(pi/2)@ry(.5));h.save('drop_'+kind)
  if kind=='ranger':
   h=Mesh();join(h,m,V(0,-.116,0),rz(pi/2)@ry(pi/2));h.save("stashedBow")
  if kind=='knife':
   h=Mesh();join(h,m,V(0,-.021,0),rz(.13));h.save("stashedKnife")
 arrow=arrow_model(False)
 arrow_model(True).save("boneArrow")
 back_quiver()
 arrow.save("handArrow");h=Mesh();join(h,arrow,V(0,.26,0),rx(pi/2));h.save("quiverArrow")
 from survivors import build
 build()
if __name__=="__main__":allgear()
