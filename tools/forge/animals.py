"""Sculpt three north-forest species and skin them with continuous anatomical weights."""
from mesh import *
import vtk
from vtk.util.numpy_support import numpy_to_vtk,vtk_to_numpy
class Sculpt:
 def __init__(self,step):
  self.step=step;self.org=V(-.79,-.08,-1.47);self.dims=np.ceil(V(1.58,2.13,3.21)/step).astype(int)
  self.s=np.full(self.dims,.56,'f')
 def lobe(self,center,radii,blend=.044,end=None,roundness=2.):
  a=V(*center);r=V(*radii);B=np.eye(3)
  if end is not None:
   b=V(*end);d=norm(b-a);right=norm(X-d*d[0]);y=np.cross(d,right);B=np.array([right,y,d])
   r[2]+=np.linalg.norm(b-a)/2;a=(a+b)*.5
  rad=(np.abs(B.T)@r+blend*1.1)
  lo=np.maximum(0,np.floor((a-rad-self.org)/self.step).astype(int));hi=np.minimum(self.dims,np.ceil((a+rad-self.org)/self.step).astype(int))
  sl=tuple(slice(i,j) for i,j in zip(lo,hi))
  x,y,z=np.ogrid[sl]
  xx=(x*self.step+self.org[0]-a[0]).astype('f');yy=(y*self.step+self.org[1]-a[1]).astype('f');zz=(z*self.step+self.org[2]-a[2]).astype('f')
  q=[np.abs((xx*t[0]+yy*t[1]+zz*t[2])/size)**roundness for t,size in zip(B,r)]
  d=((q[0]+q[1]+q[2])**(1/roundness)-1)*min(r)
  old=self.s[sl]
  old[:]=np.minimum(old,d)-np.maximum(0.,blend-np.abs(old-d))**2/(4*blend)
 def surface(self,nfaces):
  data=vtk.vtkImageData();data.SetDimensions(*self.dims);data.SetOrigin(*self.org);data.SetSpacing(*[self.step]*3)
  data.GetPointData().SetScalars(numpy_to_vtk(self.s.flatten(order='F'),deep=True))
  f=vtk.vtkFlyingEdges3D();f.SetInputData(data);f.SetValue(0,0.);f.ComputeNormalsOff();f.Update()
  t=vtk.vtkQuadricDecimation();t.SetInputData(f.GetOutput());t.SetTargetReduction(1-nfaces/f.GetOutput().GetNumberOfCells());t.VolumePreservationOn();t.Update()
  o=t.GetOutput()
  v=vtk_to_numpy(o.GetPoints().GetData()).astype(float)
  tri=vtk_to_numpy(o.GetPolys().GetData()).reshape(-1,4)[:,1:][:,::-1].copy()
  return v,tri

def build(kind,low):
 deer=kind=='deer';wolf=kind=='wolf';bear=kind=='bear'
 sculpt=Sculpt((.017 if bear else .014) if low else (.010 if bear else .0078))
 L=sculpt.lobe
 def tube(a,b,w,d,end,blend=.035):L(a,(w,d,end),blend,b)
 m=Mesh();bones=[]
 def bone(name,p,parent=0):
  bones.append([name,parent,p[0],p[1],-p[2]])
 bone('body',[0,0,0],-1)
 if wolf:
  # Narrow waist, sloping back, chest ruff, wedge-shaped skull.
  L((0,.654,.085),(.195,.238,.49));L((0,.69,-.20),(.151,.169,.38),.084)
  L((0,.664,-.369),(.177,.199,.221),.083)
  L((0,.64,.319),(.185,.264,.216),.061)
  tube((0,.698,.288),(0,.904,.596),.178,.205,.157,.093)
  tube((0,.829,.422),(0,.968,.691),.144,.156,.096,.073)
  L((0,.943,.702),(.143,.15,.167),.058)
  tube((0,.935,.763),(0,.896,.974),.077,.079,.053,.041)
  tube((0,.859,.743),(0,.826,.95),.066,.042,.043,.018)
  for s in (-1,1):
   L((s*.083,.90,.712),(.088,.115,.126),.047)
   tube((s*.042,.991,.815),(s*.108,1.012,.78),.031,.029,.017,.024)
   tube((s*.08,.887,.594),(s*.183,.792,.506),.038,.059,.069,.056)
  tube((0,.708,-.498),(0,.458,-.746),.069,.085,.075,.04)
  tube((0,.536,-.685),(0,.271,-.83),.097,.099,.063,.052)
  tube((0,.344,-.798),(0,.214,-.93),.061,.06,.053,.045)
  neck=(0,.717,.325);skull=(0,.898,.625);tail=(0,.713,-.506)
  front=[[.122,.723,.304],[.132,.416,.249],[.129,.151,.323],[.131,.064,.336]]
  hind=[[.126,.683,-.366],[.131,.452,-.246],[.132,.219,-.476],[.136,.064,-.441]]
  legw=[[.094,.12,.064,.074,.039,.045,.032],[.112,.154,.072,.077,.037,.046,.03]]
  ear=(.079,1.009,.66);ey=(.102,.96,.821);nose=(0,.907,1.008)
 elif deer:
  L((0,1.042,.086),(.266,.298,.61));L((0,1.08,-.315),(.232,.227,.427),.101)
  L((0,1.063,-.515),(.25,.275,.267),.089)
  L((0,1.043,.394),(.243,.324,.236),.079)
  tube((0,1.102,.425),(0,1.586,.73),.177,.211,.193,.111)
  tube((0,1.381,.627),(0,1.658,.761),.141,.163,.097,.06)
  L((0,1.664,.812),(.139,.148,.165),.04)
  tube((0,1.634,.859),(0,1.494,1.071),.088,.094,.064,.043)
  tube((0,1.545,.825),(0,1.434,1.047),.069,.052,.044,.032)
  for s in (-1,1):
   L((s*.064,1.595,.823),(.067,.098,.123),.038)
   tube((s*.079,1.694,.945),(s*.121,1.705,.85),.032,.024,.021,.022)
  tube((0,1.19,-.705),(0,1.039,-.811),.07,.058,.052,.028)
  neck=(0,1.128,.414);skull=(0,1.576,.74);tail=(0,1.201,-.718)
  front=[[.166,1.103,.412],[.166,.661,.355],[.157,.486,.472],[.157,.132,.467]]
  hind=[[.149,1.102,-.491],[.162,.726,-.337],[.159,.459,-.605],[.154,.121,-.501]]
  legw=[[.105,.161,.064,.072,.039,.044,.032],[.134,.197,.082,.093,.045,.044,.029]]
  ear=(.089,1.735,.735);ey=(.112,1.665,.905);nose=(0,1.501,1.118)
 else:
  L((0,.917,.055),(.45,.482,1.013));L((0,.908,-.571),(.439,.465,.52),.168)
  L((0,1.089,.506),(.393,.479,.48),.185)
  L((0,.911,.656),(.377,.454,.486),.146)
  tube((0,1.112,.668),(0,1.198,1.068),.33,.327,.278,.154)
  L((0,1.193,1.164),(.283,.291,.309),.069)
  tube((0,1.137,1.291),(0,1.061,1.57),.158,.149,.092,.057)
  tube((0,1.011,1.236),(0,.96,1.533),.142,.077,.054,.041)
  for s in (-1,1):
   L((s*.151,1.102,1.19),(.151,.166,.197),.072)
   tube((s*.052,1.295,1.37),(s*.19,1.275,1.32),.041,.039,.029,.035)
   L((s*.211,1.417,1.079),(.105,.119,.079),.031)
  L((0,.961,-1.056),(.084,.092,.113),.031)
  neck=(0,1.072,.651);skull=(0,1.149,1.013);tail=(0,1.,-1.026)
  front=[[.249,1.157,.553],[.261,.603,.475],[.275,.237,.652],[.278,.121,.643]]
  hind=[[.244,1.008,-.601],[.263,.536,-.486],[.256,.246,-.705],[.269,.128,-.613]]
  legw=[[.194,.229,.149,.169,.104,.119,.102],[.224,.305,.175,.209,.118,.145,.096]]
  ey=(.159,1.233,1.393);nose=(0,1.087,1.646)
 bone('neck',neck);bone('skull',skull,1);bone('tail',tail)
 for j,limb in enumerate([front,hind]):
  for s in (-1,1):
   joints=[(s*x,y,z) for x,y,z in limb]
   a,b,c,d=joints;w=legw[j];base=len(bones)
   for i,pt in enumerate(joints):bone('leg%d_%d_%d'%(j,int(s>0),i),pt,0 if i==0 else base+i-1)
   tube(a,b,w[0],w[1],w[0]*.85,w[0]*.61)
   L(b,(w[2]*1.17,w[2]*1.4,w[3]*1.1),w[2]*.49)
   tube(b,c,w[2],w[3],w[2]*.62,w[2]*.61)
   L(c,(w[4]*1.2,w[5]*1.28,w[5]*1.25),w[4]*.67)
   tube(c,d,w[6],w[4],w[6]*.67,w[4]*.56)
   L(d,(w[6]*1.25,w[6]*1.31,w[6]*1.42),w[6]*.59)
   if deer:
    tube(d,(d[0],.053,d[2]+.041),.029,.031,.023,.017)
    for side in (-1,1):
     m.ball(V(*d)+V(side*.023,.042-d[1],.078),V(.022,.042,.059),'292423',9,6,aux=(1,0),rot=-.27)
   else:
    k=1.69 if bear else 1.
    foot=V(d[0],.057*k,d[2]+.042*k)
    L(foot,(.073*k,.054*k,.112*k),.029)
    for i in range(5 if bear else 4):
     o=foot+V((i-(2 if bear else 1.5))*.031*k,-.011*k,(.084-.017*abs(i-1.5))*k)
     L(o,(.022*k,.037*k,.051*k),.009)
     m.sweep([o+Z*.029*k,o+Z*.052*k,o+Z*(.085 if bear else .064)*k-Y*.026*k],[.009*k,.007*k,.001],'261e18',6,aux=(1,0))
 v,tri=sculpt.surface((6300 if low else 28600) if not bear else (8200 if low else 35700))
 x,y,z=v.T;x=np.abs(x)
 a=field(v*5.7);b=field(v*25.8);c=field(v*97.);variation=(a-.5)*.11+(b-.5)*.049+(c-.5)*.022
 def patch(to,mask):
  nonlocal colors
  colors=lerp(colors,rgb(to),np.clip(mask,0.,1.)[:,None])
 def spot(o,r):
  return 1-smooth(.36,1.15,np.linalg.norm((np.stack((x,y,z),axis=-1)-o)/r,axis=1)+variation*3)
 if wolf:
  colors=rgb('988675')
  patch('504f4a',smooth(.54,.91,y+variation+.073*np.cos(z*4)))
  patch('403d39',smooth(.64,.85,y+.8*variation+.023*np.sin(z*9))*smooth(.32,.23,z))
  patch('ded0b3',1-smooth(.51,.68,y+variation))
  patch('e3dbca',spot((.051,.674,.556),(.19,.254,.14)))
  patch('d4c7b1',spot((.135,.875,.713),(.139,.119,.23)))
  patch('d7cdbf',spot((0,.856,.924),(.107,.102,.164)))
  patch('4d433b',spot((0,.945,.9),(.061,.086,.164)))
  patch('28241f',spot(ey,(.069,.042,.077)))
  patch('d7bd95',spot((.082,1.009,.806),(.038,.027,.037)))
  patch('352f2d',smooth(-.741,-.915,z))
 elif deer:
  colors=rgb('98633d')
  patch('623723',smooth(.84,1.353,y+variation*2))
  patch('59412d',smooth(.296,.633,z+variation)*smooth(1.,1.263,y))
  patch('b4845a',smooth(1.48,1.68,y+variation))
  patch('dec29a',spot((.11,.868,-.115),(.17,.14,.571)))
  patch('dfc9a7',spot((.066,1.097,-.761),(.176,.206,.083)))
  patch('e4d7bf',spot((0,1.446,.947),(.118,.091,.207)))
  patch('33261f',smooth(.46,.057,y+variation))
  patch('e9d8bd',spot(ey,(.057,.042,.067)))
  patch('261c17',spot(ey,(.034,.029,.05)))
  patch('392a22',spot(nose,(.106,.084,.093)))
 else:
  colors=rgb('593c2a')
  patch('32241c',smooth(.875,.25,y+variation))
  patch('977150',smooth(1.,1.61,y+variation+.04*np.sin(z*9))*.81)
  patch('ab8558',smooth(1.27,1.526,z+variation*.41)*.88)
  patch('37251d',spot(ey,(.109,.089,.133)))
  patch('241e19',spot(nose,(.213,.147,.147)))
  patch('2f211b',smooth(.26,.061,y))
 colors*=((.74+.28*a+.185*(b-.48)+.22*c))[:,None]
 m.add(v,tri,colors,uv=np.c_[x+.673*z,y+.16*z])
 coat=m.parts[-1][0]
 if not low:
  # Tapered tufts, growing down and back from the coat. Root and tip share the local rig.
  rng=np.random.default_rng(744)
  amount=12500 if bear else (8400 if wolf else 3600)
  n=coat[:,3:6]
  ids=rng.choice(len(v),size=amount)
  ids=ids[(y[ids]>.13)&(z[ids]<(1.29 if bear else (.79 if wolf else .89)))]
  basept=v[ids];nn=n[ids]
  length=(.26+.74*smooth(.17,.57,y[ids]))[:,None]*rng.uniform(.36,1.05,len(ids))[:,None]*(.062 if bear else (.049 if wolf else .026))
  direction=norm(rng.normal(0,.22,basept.shape)+nn*.38-Y*.81-Z*.67)
  width=norm(np.cross(direction,nn))*length*.135
  tip=basept+direction*length+nn*length*.26
  pp=np.stack([basept-width-nn*.003,basept+width-nn*.003,tip],axis=1).reshape(-1,3)
  tc=np.repeat(colors[ids]*rng.uniform(.69,1.31,(len(ids),1)),3,axis=0)
  m.add(pp,np.arange(len(pp)).reshape(-1,3),tc,np.repeat(nn,3,axis=0),uv=np.c_[pp[:,0]+.673*pp[:,2],pp[:,1]+.16*pp[:,2]])

 # Facial details, keratin and ear cartilage.
 kn=1.79 if bear else 1.
 m.ball(V(*nose),V(.055,.035,.034)*kn,'201e1c',16,10,aux=(2,0))
 for s in (-1,1):
  side=V(s,1,1)
  m.ball(V(*nose)+V(s*.031,.01,.031)*kn,V(.013,.009,.006)*kn,'0e0e0f',9,6,aux=(1,0))
  e=V(*ey)*side
  outward=norm(V(.78*s,0,.62) if deer else V(.55*s,.03,.87))
  k=.023 if bear else (.021 if deer else .0179)
  m.ball(e,V(1.45,.90,1.21)*k,'1b1612',12,9,aux=(2,0))
  m.ball(e+outward*k*.68,V(.75,.62,.58)*k,'af7b31' if wolf else '5d3d22',12,8,aux=(3 if wolf else 2,0))
  m.ball(e+outward*k*.99,V(.44,.49,.43)*k,'0b0c0c',9,6,aux=(2,0))
  m.ball(e+outward*k*1.30+Y*k*.32,V(.15,.16,.15)*k,'fff8de',8,5,aux=(1,0))
  if wolf:
   for j in [1,-1]:
    p=[e+outward*.012+V(s*t*.021,j*.012*(1.-t*t)+t*.004,-t*.013) for t in [-1.,-.66,-.28,0,.4,.7,1.]]
    m.sweep(p,[.004,.006,.007,.006,.006,.005,.003],'41382e' if j==1 else '524336',6,aux=(1,0))
   for j in range(4):
    a=V(s*.069,.862+j*.004,.934-j*.012)
    m.sweep([a,a+V(s*.044,-.004,.026-j*.007),a+V(s*.097,-.018,.027-j*.018)],[.0012,.00085,.0001],'988a73',4,aux=(1,0))
  if bear:
   m.ball(V(s*.22,1.44,1.14),V(.07,.08,.034),'39271e',12,8)
   mouth=[V(s*.172,1.023,1.316),V(s*.157,.997,1.4),V(s*.13,.995,1.523),V(s*.094,.994,1.587),V(0,.997,1.607)]
  else:
   base=V(*ear)*side
   top=base+(V(s*.251,.153,-.068) if deer else V(.063*s,.198,-.013))
   axis=norm(top-base);lateral=norm(np.cross(axis,Z))
   def leaf(color,width,forward,fringe):
    p=[];f=[];normals=[]
    for j in range(10):
     u=j/9;t=lerp(fringe,1-fringe,u);o=lerp(base,top,t)+Z*(forward+.026*sin(pi*t))
     w=(.057 if deer else .068)*width*(.06+(1-t)**.81*(.98+sin(3.2*t)*.46))
     if deer:w*=.5+1.29*sin(pi*t)
     for b in range(12):
      a=b*pi/6
      p.append(o+lateral*w*cos(a)+Z*w*.47*sin(a))
      if j:
       a1=(j-1)*12+b;a2=(j-1)*12+(b+1)%12
       f.extend([(a1,a2,a1+12),(a2,a2+12,a1+12)])
    m.add(p,f,color)
   leaf('71472d' if deer else '4e493e',1.,0.,0.)
   leaf('b59d7e' if deer else '977a6d',.68,.024,.135)
   if deer:mouth=[V(s*.073,1.486,.99),V(s*.068,1.448,1.05),V(.044*s,1.439,1.088),V(0,1.437,1.099)]
   else:mouth=[V(s*.107,.838,.805),V(s*.080,.839,.861),V(s*.074,.843,.932),V(.056*s,.845,.978),V(0,.846,.991)]
  m.sweep(mouth,.0046*kn,'251a16',6,aux=(1,0))
  if deer:
   def rack(points,radii):
    col=[lerp(rgb('714725'),rgb('ecce95'),(.8 if d<.013 else .13+i*.027)) for i,d in enumerate(radii)]
    m.sweep([V(*point)*side for point in points],radii,col,8 if low else 11,aux=(1,0))
   rack([(.068,1.765,.847),(.104,1.871,.85),(.193,1.993,.733),(.284,2.104,.539),(.356,2.228,.4),(.443,2.407,.362),(.472,2.558,.416)],[.035,.037,.034,.029,.024,.016,.003])
   rack([(.105,1.874,.844),(.153,1.918,.974),(.174,2.045,1.061),(.156,2.146,1.069)],[.023,.018,.012,.002])
   rack([(.172,1.968,.77),(.206,2.095,.843),(.221,2.281,.884)],[.021,.014,.002])
   rack([(.273,2.087,.564),(.351,2.219,.615),(.371,2.431,.714)],[.024,.016,.002])
   rack([(.356,2.226,.409),(.392,2.383,.505),(.398,2.528,.589)],[.018,.012,.002])
   rack([(.384,2.286,.39),(.473,2.404,.311),(.553,2.482,.29)],[.021,.012,.002])
   for i in range(4):m.ball(V(s*(.087+i*.008),1.812+i*.013,.858),V(.042,.012,.039),'86613f',10,5,aux=(1,0))
 # Project anatomical envelopes onto the surface and normalize the four strongest influences.
 arr,faces=m.arrays();x,y,z=arr[:,:3].T
 skin=np.zeros((len(x),len(bones)));skin[:,0]=1.
 def assign(idx,val):
  skin[:]*=1.-val[:,None];skin[:,idx]+=val
 if wolf:
  neck_w=smooth(.294,.657,z+.36*(y-.66));head_w=smooth(.529,.721,z+.32*(y-.88));tail_w=smooth(-.508,-.678,z)
 elif deer:
  neck_w=smooth(1.065,1.463,y)*smooth(.095,.529,z);head_w=np.maximum(smooth(1.474,1.78,y),smooth(.734,.921,z)*smooth(1.31,1.493,y));tail_w=smooth(-.72,-.814,z)
 else:
  neck_w=smooth(.576,1.185,z+.1*y);head_w=smooth(.923,1.327,z);tail_w=smooth(-1.,-1.11,z)
 assign(1,neck_w);assign(2,head_w);assign(3,tail_w)
 for j,limb in enumerate([front,hind]):
  (ax,ay,az),(bx,by,bz),(cx,cy,cz),(dx,dy,dz)=limb
  loc=1 if j==0 else -1
  for s in [-1,1]:
   cond=smooth(-.02,.04,s*x)*smooth(-.02,.13,z*loc)
   idx=4+j*8+int(s>0)*4
   radius=.225 if bear else .145 if deer else .102
   low_leg=smooth(ay*.77,by*.87,y)
   rootw=smooth(ay+.037,by,y)*smooth(.24*ax,.81*ax,s*x)*smooth(2*radius,.82*radius,abs(z-az))
   assign(idx,cond*np.maximum(rootw,low_leg))
   for seg,piv in enumerate([by,cy,dy]):
    spread=min(radius*.71,(by-cy)*.38,(cy-dy)*.44)
    assign(idx+seg+1,cond*smooth(piv+spread,piv-spread,y))
 ids=np.argsort(skin,axis=-1)[:,-4:];weights=np.take_along_axis(skin,ids,axis=-1);weights/=weights.sum(axis=1,keepdims=True)
 name='wild_'+kind+('_lod' if low else '')
 print(name,len(arr),m.save(name,(ids,weights)),flush=True)
 if not low:(root/'assets'/(kind+'_skeleton.json')).write_text(json.dumps(bones))
if __name__=='__main__':
 import sys
 for kind in (sys.argv[1:] or ['wolf','deer','bear']):
  for lod in [False,True]:build(kind,lod)

