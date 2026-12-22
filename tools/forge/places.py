"""Solid cave vaults, mineral veins, relic equipment and camp props."""
from kit import *
snow='d4e0e6';granite='535e65'
def stone(m,w,r,c,N=13,power=.72,spin=.0,cap=False):
 a,f=sphere(N,int(N*.69))
 a=np.sign(a)*np.abs(a)**power
 a*=rng.uniform(.926,1.07,(len(a),1))
 a=a*np.array(r)
 a=a@ry(spin).T
 colors=rgb(c)*rng.uniform(.83,1.12,(len(a),1))
 if cap:
  mask=smooth(r[1]*.23,r[1]*.53,a[:,1]+.09*a[:,0]+.16*a[:,2])
  colors=lerp(colors,rgb(snow),mask[:,None])
  a[:,1]+=mask*.094
 m.add(w+a,f,colors)
def lantern(m,place,y):
 col='ffce7e'
 for a,b,r,c,q in [(0,.084,.173,iron,.2),(.08,.106,.2,brass,.163),(.106,.412,.138,col,.143),(.412,.467,.19,iron,.174),(.467,.545,.213,strap,.075),(.545,.611,.074,brass,.05)]:
  tube(m,place+Y*a,place+Y*b,r,c,12,q)
 for j in range(6):
  off=ry(j*pi/3)@X*.148
  tube(m,place+off+Y*.1,place+off+Y*.42,.009,iron,6)
 tube(m,place+Y*.61,place+Y*y,.014,iron,6)
def cave(mine):
 m=Mesh();world=json.loads((root/'assets/world.json').read_text())
 arch=np.array(world['arch']).T
 p=[];f=[];c=[];n=42
 for j,depth in enumerate(np.linspace(-.11,21.93,52)):
  width=np.interp(depth,*arch[:2]);h=np.interp(depth,arch[0],arch[2])
  for i,t in enumerate(np.linspace(.0,pi,n+1)):
   x=np.sign(cos(t))*abs(cos(t))**.61*width
   y=-.13+(h+.13)*sin(t)**.81
   und=.16*sin(depth*1.72+t*7.)+.22*cos(t*12.-depth*.91)+U(-.135,.145)
   q=V(x+cos(t)*(und+.21),y+und*sin(t),-depth)
   p.append(q)
   c.append(rgb('5c5145' if mine else '515960')*U(.75,1.19))
   if i and j:
    b=j*(n+1)+i
    f.extend([(b-n-2,b-n-1,b),(b-n-2,b,b-1)])
 m.add(p,f,c)
 box(m,V(0,.047,-11.72),V(6.4,.046,11.85),'534e47',.01)
 # Continuous arched front rim, a closed rear wall and snow-covered outer moraine.
 stone(m,V(0,2.4,-23.48),(5.09,4.14,1.56),granite,24)
 for s in [-1,1]:
  for j in range(7):
   d=j*3.59
   stone(m,V(9.78*s,2.24,-d-1.42),(3.86,U(5.4,8.85),4.13),granite,17,.64,0,True)
   stone(m,V(12.311*s,.21,-d-1.1),(2.14,U(3.21,6.1),2.72),'58616b',13,.82,0,True)
  for j in range(5):
   stone(m,V(s*6.37,-.07+j*1.37,-.79),(3.09,U(1.34,2.5),1.2),granite,20,.62,0,j==4)
  for j in range(82):
   d=U(.3,21.44);w=np.interp(d,*arch[:2]);l=U(.06,.345)
   stone(m,V((w-.136)*s,U(.02,.16),-d),(l,l*U(.61,1.32),l*U(.82,1.46)),'524b45',8)
 for i in range(6):
  stone(m,V(U(-.42,.45),7.92,-i*4.22-1.98),(8.64,U(2.,2.46),4.),granite,22,.72,0.,True)
 for j in range(4):
  stone(m,V((j-1.5)*5,1.832,-23.11),(4.1,U(5.,7.14),2.64),'485560',16,.78,.0,True)
 for j in range(61):
  a=U(.01,pi-.01);x=np.sign(cos(a))*abs(cos(a))**.65*3.64;y=sin(a)**.74*5.63
  stone(m,V(x,y,.056),(U(.25,.79),U(.31,.77),U(.18,.63)),'6e777c',10,.68,.0,y>3.)
 for j in range(64):
  x=U(-3.1,3.1);y=5.1-1.86*abs(x/3.2)**2.+U(.04,.31)
  tube(m,V(x,y,.198),V(x+U(-.05,.05),y-U(.14,.97),.226),U(.021,.11),'acccdf',7,.001)
 # Old timbers and steel staples.
 for d in ([.0,3.3,7.1,10.87,14.61,18.55] if mine else [.12,8.6,17.1]):
  w=np.interp(d,*arch[:2])-.12
  for s in [-1,1]:
   box(m,V(s*w,2.17,-d),V(.132,2.28,.18),wood)
   for h in [.49,3.15,3.86]:box(m,V(s*w,h,-d),V(.147,.045,.198),iron)
   tube(m,V(w*s,2.94,-d),V((w-1.13)*s,4.236,-d),.105,wood,7)
  box(m,V(0,4.296,-d),V(w+.28,.166,.221),wood)
 if mine:
  for i in range(34):
   box(m,V(0,.106,-.63*i),V(.856,.032,.099),'523429',.145,ry(U(-.04,.04)))
  for s in [-1,1]:box(m,V(s*.567,.168,-10.48),V(.033,.039,10.531),'596167',.1)
 for x,y,z in world['lamps']:lantern(m,V(x,y,z),4.94-y)
 o=Mesh();join(o,m,R=ry(pi) if mine else np.eye(3))
 print('Vault',o.save('mineMesh' if mine else 'cavern'))
def ores():
 m=Mesh()
 for j in range(10):
  a=j*pi*.2
  stone(m,V(cos(a)*.37,.154,sin(a)*.37),(.35,U(.306,.57),.336),granite,10,.63,a)
 m.save("oreBase")
 for i,name in enumerate(['oreCrystal','ironCrystal','copperCrystal']):
  m=Mesh()
  for j in range(33):
   p=ry(j*2.39)@Z*U(.0,.597)
   q=p+Y*U(.23,.432)
   d=norm(p*1.14+Y*U(.31,.893))
   col=rgb(['e8b02e','b0becf','c16b38'][i])*U(.68,1.25)
   m.sweep([q,q+d*.241,q+d*.378,q+d*.481],[.116,.132,.107,.004],[col*.68,col,col*1.2,col*1.32],6)
  m.save(name)
def chest():
 for lid in [True,False]:
  m=Mesh()
  for j in range(7):
   if lid:box(m,V(0,.036,(j-3)*.131),V(.893,.087,.0635),rgb(wood)*U(.92,1.29))
   else:box(m,V(0,.065+j*.107,0),V(.902,.052,.452),rgb(wood)*U(.81,1.16))
  for s in [-1,1]:
   x=.671*s
   if lid:box(m,V(x,.051,0),V(.051,.1,.482),iron)
   else:
    box(m,V(x,.411,0),V(.057,.402,.482),iron)
    for y in [.066,.245,.463,.729]:m.ball(V(x,y,.485),V(.017,.017,.007),brass,6,5)
  if not lid:
   box(m,V(0,.712,.468),V(.098,.115,.028),iron)
   box(m,V(0,.611,.513),V(.076,.063,.029),brass)
  m.save('supplyLid' if lid else 'supplyBox')
def fire():
 for lit in [False,True]:
  m=Mesh()
  for k in range(14):
   a=k*pi/7
   stone(m,ry(a)@Z*.536+Y*.048,(U(.11,.18),U(.09,.166),.136),'44413f',10,.78,a,not lit and k%3==0)
  for j in range(12):
   d=ry(j*pi/6)@X
   a=d*.397+Y*.065;b=-d*.047+Y*U(.26,.39)
   tube(m,a,b,.065,'36251c' if lit else '714325',11,.046)
   tube(m,a,a+d*.015,.058,'a65728' if lit else 'c18b50',11)
   for h in range(4):
    p=lerp(a,b,.144+h*.19)
    tube(m,p,p+norm(b-a)*.015,.066-.004*h,'922d0f' if lit else '4e3424',10)
  for j in range(50):
   p=V(U(-.27,.27),U(.06,.21),U(-.27,.27))
   stone(m,p,(.048,.043,.071),'fc5a1f' if lit else '483121',6)
  m.save('embers' if lit else 'logs')
def drops():
 m=Mesh()
 for j in range(13):
  a=V(U(-.28,.28),U(.06,.16),U(-.23,.23));b=a+ry(U(0,6.28))@X*U(.19,.42)
  tube(m,a,b,.021,'cabb97',8)
  for z in [a,b]:m.ball(z,V(.039,.042,.042),'bcac8a',9,6)
 m.save('bonePile')
 single=Mesh()
 tube(single,V(-.18,0,0),V(.18,0,0),.026,'cabb97',9)
 for s in [-1,1]:
  for j in [-1,1]:single.ball(V(s*.172,.016,.024*j),V(.043,.047,.034),'e4d6b1',10,7)
 single.save('drop_bone')
 for name,col in [('hide','98562e'),('bearhide','44301d'),('wpelt','897968')]:
  m=Mesh();k=.14 if name=='bearhide' else .095
  tube(m,V(-.236,k*.56,0),V(.236,k*.56,0),k,col,16)
  for x in [-.237,.237]:
   for i in range(4):hoop(m,V(x,k*.56,0),X,k*(1.-i*.24),.009,'cdaa79')
  for x in [-.135,.135]:hoop(m,V(x,k*.56,0),X,k,.023,strap)
  m.save('drop_'+name)
 for name,col in [('iron','808891'),('copper','a75e31'),('stone','56504d'),('sulfur','cc9423')]:
  m=Mesh()
  for j in range(5):stone(m,V(U(-.1,.1),U(.014,.092),U(-.084,.11)),(.097,.084,.124),col,10,.64)
  m.save('drop_'+name)
 for name,col in [('meat','6d361d'),('raw','943027')]:
  m=Mesh();m.ball(V(0,.051,0),V(.16,.045,.112),'c0a184',15,10)
  for x in [-.058,.056]:m.ball(V(x,.067,0),V(.089,.043,.106),col,15,9)
  m.save('drop_'+name)
 m=Mesh()
 for j in range(3):
  a=V(-.33,.047,-.128+j*.111);tube(m,a,a+X*.66,.075,wood,10)
  for q in [a,a+X*.661]:tube(m,q-X*.003,q+X*.003,.067,'b48454',10)
 m.save('drop_wood')
 for name in ['satchel','drop_skin','drop_matches','drop_arrows','drop_barrows']:
  m=Mesh()
  if 'arrows' in name:
   for j in range(4):
    a=V(j*.027,.06,-.31);tube(m,a,a+Z*.61,.01,ash,8)
    tube(m,a+Z*.61,a+Z*.68,.023,steel if name=='drop_arrows' else 'dec79d',4,.002)
    tube(m,a,a+Z*.12,.02,'a7472e',6)
  elif name=='drop_matches':
   box(m,V(0,.017,0),V(.08,.022,.054),'955224')
   box(m,V(.016,.039,0),V(.047,.003,.05),'bfa671')
  else:
   m.ball(V(0,.083,0),V(.135,.119,.132),hide,14,9)
   tube(m,Y*.124,Y*.267,.107,hide,14,.059)
   hoop(m,Y*.217,Y,.089,.012,strap)
  m.save(name)
if __name__=="__main__":
 rng=np.random.default_rng(18085);U=rng.uniform
 cave(False);cave(True);chest();ores();fire();drops()

