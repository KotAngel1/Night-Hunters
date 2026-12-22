from mesh import *
# One surface per tree. UV2.x distinguishes solid bark, cut wood and needles.
def radial(a):return V(cos(a),0,sin(a))
def trunk(m,height,bend,seed,lod,stump=False):
 r=random.Random(seed*37+3);U=r.uniform
 sides=[19,10,6][lod]
 ys=[-.47,.04,.22,.59,1.3,2.1]+[height*(.26+.73*t/8) for t in range(9)]
 if lod:ys=[-.4,.26,1.65,height*.48,height*.8,height*.98]
 if stump:ys=[-.4,.045,.238,.415]
 k=U(.79,1.18);p=[];f=[];c=[];uv=[];n=[]
 for j,y in enumerate(ys):
  pos=bend*(y/height)**2+Y*y
  for i in range(sides+1):
   a=i*2*pi/sides;axis=radial(a)
   radius=.217*k*(1.-max(0,y)/height)**.84
   root=(.185+.09*sin(a*5+seed)+.04*sin(7.*a))*max(0,1.-max(0,y)/.48)**2
   p.append(pos+axis*(root+radius*(1+.073*sin(11*a+y*.4)+.065*sin(a*3+seed))))
   c.append(rgb('634939')*(.95+.12*sin(7*a+seed)+.085*sin(a*11+y))*(.74+.26*smooth(.0,.63,y)))
   uv.append((i/sides*2.7,y*.414));n.append(norm(axis+Y*(.15 if y<.22 else .053)))
   if i and j:
    b=j*(sides+1)+i
    f.extend([(b-sides-2,b-1,b),(b-sides-2,b,b-sides-1)])
 m.add(p,f,c,n,uv)
 if stump:
  points=np.array([p[-sides-1+i] for i in range(sides)])
  m.add(points,[(0,i+1,i) for i in range(1,sides-1)],'c39760',Y,points[:,[0,2]],(2,0))
 if lod==0:
  for i in range(8):
   d=radial(2*pi*i/8+U(-.18,.18))
   m.sweep([d*.11+Y*.326,d*.32+Y*.097,d*.67-Y*.086,d*.82-Y*.19],[.084,.099,.063,.01],"564335",6)
  if not stump:
   for j in range(18):
    d=radial(U(0,6.28));y=U(.53,3.8);a=Y*y+bend*(y/height)**2+d*.162
    m.sweep([a,a+d*.168+Y*.055,a+d*U(.22,.49)+Y*U(.03,.24)],[.032,.023,.005],'593d2e',6)
def tree(idx,lod):
 r=random.Random(347+idx*177);U=r.uniform
 m=Mesh();H=U(9.2,14.4);W=U(1.84,2.71);bottom=U(1.48,2.49)
 if idx==1:bottom=2.58
 if idx==8:bottom=2.16
 bend=radial(U(0,6.28))*U(.07,.62)
 trunk(m,H,bend,idx,lod)
 angle=0
 def card(start,d,length,width,rise,droop,tilt,twist,atlas,shade,cut):
  p=[];f=[];col=[];uv=[];normal=[];sig=[]
  h=V(-d[2],0,d[0])
  for j in range(cut+1):
   t=j/cut
   center=start+length*t*d+Y*(rise*t-droop*sin(t*2.22))+h*(twist*t*t)
   roll=tilt+.24*twist*t
   width_axis=h*cos(roll)+Y*sin(roll)
   for side in (-1,1):
    p.append(center+side*width*.5*width_axis)
    # Inclined normals avoid the billboard-like light jump of a plane viewed edge-on.
    normal.append(norm(.46*d+side*.37*h+Y*(.52+.47*cos(roll))))
    uv.append(((atlas%2+.004+.992*t)*.5,(atlas//2+.5+side*.495)*.25))
    sig.append((1.,t))
    col.append(V(.98,1.,1.02)*shade*(.51+.55*t**.48))
   if j:
    a=(j-1)*2;f.extend([(a,a+1,a+2),(a+2,a+1,a+3)])
  m.add(p,f,col,normal,uv,sig)
 turns=[17,13,10][lod]
 for j in range(turns):
  h=(j+.06)/turns;y=lerp(bottom,H,h)
  w=W*pow(1-h,.71)*(.9+.13*sin(j*4.77+idx))
  branches=[8,7,5][lod]+(1 if j<5 else -1 if h>.84 else 0)
  angle+=U(1.24,2.14)
  for i in range(branches):
   a=angle+(i+U(-.21,.21))*2*pi/branches;d=radial(a)
   size=U(.79,1.17)*w*(1+.037*lod)+.15
   o=Y*(y+U(-.19,.25))+bend*(y/H)**2
   rise=size*U(.08,.33)+h*h*.54
   droop=size*U(.22,.49)*(1-h)+U(.06,.17)
   shade=U(.74,1.06)*(.81+.19*h)
   kink=U(-.27,.27)*size
   t=r.randrange(8);cross=V(-d[2],0,d[0])
   if lod==0 and h<.83:
    m.sweep([o+size*q*d+Y*(rise*q-droop*sin(q*2.22))+cross*(kink*q*q) for q in (0,.28,.61,.91)],[.038,.029,.015,.003],'4a3b2e',5,caps=False)
   card(o,d,size,size*(.43+.094*lod)+.19,rise,droop,U(-.43,.43),kink,t,shade,[4,3,2][lod])
   if lod<2 or i%2==0:
    card(o,d,size*.968,size*(.31+.075*lod)+.19,rise-.075,droop*1.04,U(1.21,1.98),kink,r.randrange(8),shade*.89,3 if lod==0 else 2)
   if lod==0:
    for side in [-1,1]:
     for q in [.29,.59]:
      sub=o+size*q*d+Y*(rise*q-droop*sin(q*2.22))+cross*(kink*q*q)
      ln=size*U(.32,.54)*(1.23-.61*q)
      card(sub,radial(a+side*U(.54,1.14)),ln,ln*.51+.1,U(-.18,.13),ln*U(.18,.47),side*U(.36,1.08),.02,r.randrange(8),shade,2)
 for i in range(6):
  card(Y*(H-.73)+bend,radial(i*2.4),U(.12,.34),.39,U(.72,1.19),.04,U(-.7,.7),.02,r.randrange(8),1.,2)
 return m.save(['tree','mid','far'][lod]+str(idx))
def rock(idx):
 rng=np.random.default_rng(idx*7+542);U=rng.uniform
 p,f=sphere(26,16)
 p=np.sign(p)*np.abs(p)**U(.58,.8)
 p*=V(U(.72,.94),U(.7,1.11),U(.68,.92))
 x,y,z=p.T
 p[:,1]+=.14*x-.16*z
 p*=np.expand_dims(.85+.26*field(p*2.1+idx)+.078*field(p*5+idx),1)
 p[:,1]+=.18
 c=rgb('5f625e')[None,:]*(.66+.63*field(p*3.1+idx))[:,None]
 m=Mesh();m.add(p,f,c)
 a,tri=m.arrays()
 # A continuous snow cap follows ledges with a rolled edge.
 top=smooth(.15,.64,a[:,4]+(field(p*5.2)-.5)*.8)*smooth(.12,.62,p[:,1])
 a[:,1]+=top*.106
 a[:,9]=top
 m.parts=[(a,tri)]
 return m.save('rock'+str(idx))
def grass(i):
 m=Mesh();rng=random.Random(29*i);U=rng.uniform
 if i in (0,3,6):
  for j in range(5):
   d=radial(j*2.4);l=U(.16,.42)
   p=Y*(-.045)+d*U(.03,.12);tip=p+Y*l+d*.096
   m.sweep([p,lerp(p,tip,.6)-d*.056,tip],[.007,.005,.0025],'684e37',3)
   for s in [-1,1]:
    mid=lerp(p,tip,U(.44,.67));b=radial(j*2.4+s*1.15)
    m.sweep([mid,mid+b*.08+Y*.075,mid+b*.15+Y*.12],[.004,.003,.0015],'916649',3)
   for k in range(4):
    p=tip+radial(k*1.61)*.033+Y*U(-.022,.03)
    m.ball(p,V(.016,.017,.016),'893621' if k!=3 else '9b402c',5,4)
 else:
  for j in range(22+i):
   d=radial(U(0,2*pi));a=radial(U(0,2*pi))*.008
   p=d*U(.016,.215)-Y*.04;l=U(.13,.41)*(.82+.21*(i%3))
   mid=p+d*.043+Y*l*.68;tip=p+d*U(.081,.24)+Y*l
   m.add([p-a,p+a,mid-a*.65,mid+a*.65,tip],[(0,1,2),(2,1,3),(2,3,4)],np.array([rgb('624b36'),rgb('594435'),rgb('a47d4a'),rgb('b58d57'),rgb('efd3a4')])*U(.64,1.08))
   if j%5==1:
    m.sweep([tip-(tip-mid)*.38,tip,tip+(tip-mid)*.25],[.006,.013,.003],'bea47b',4)
 return m.save('grass'+str(i))
if __name__=="__main__":
 for i in range(10):
  print(i,[tree(i,j) for j in range(3)],flush=True)
 for i in range(8):rock(i);grass(i)
 m=Mesh();trunk(m,11,X*.02,0,0,True);m.save('stump')

