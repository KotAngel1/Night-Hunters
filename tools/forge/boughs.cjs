// Sprite atlas for individual curved boughs. Every shoot, snow load and needle is constructed here.
const {createCanvas}=require('@napi-rs/canvas'),fs=require('fs'),path=require('path')
const W=1024,H=512,canvas=createCanvas(2*W,4*H),g=canvas.getContext("2d")
let seed=9716985
const R=(a,b)=>a+(b-a)*((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296)
function stroke(x,y,x1,y1,w,col){
 g.beginPath();g.moveTo(x,y);g.lineTo(x1,y1);g.lineWidth=w;g.strokeStyle=col;g.stroke()
}
function color(c,k) {return 'rgb('+c.map(x=>Math.max(0,Math.min(255,x*k|0))).join(',')+')'}
function shoot(x,y,ang,L,r,size,shade,tip=false){
 let u=Math.cos(ang),v=Math.sin(ang)
 let a=x+u*L,b=y+v*L
 stroke(x,y,a,b,r,color([96,69,44],shade))
 const n=Math.floor(L*.66)
 for(let i=0;i<n;i++){
   let t=R(0,1.05),s=i%2?-1:1,amount=R(.3,1.55)*(1-.59*Math.pow(t,6)),al=ang+s*amount
   let startx=x+u*t*L,starty=y+v*t*L,len=R(9,24)*size
   let light=shade*R(.65,1.36)*(1+.29*t)
   stroke(startx,starty,startx+Math.cos(al)*len,starty+Math.sin(al)*len,R(1,3.8)*size,color(tip?[55,91,67]:[40,74,60],light))
   if(i%3==0)stroke(startx+2,starty,startx+Math.cos(al)*len*.98,starty+Math.sin(al)*len,1.2,color([104,138,99],light))
 }
}
function snow(x,y,ang,L,w){
 let u=Math.cos(ang),v=Math.sin(ang)
 let n=Math.max(2,L/3|0)
 let bumps=Array.from({length:n},(_,i)=>[i/n,R(.38,1.18),R(-.36,.36)])
 for(let [dz,k,col] of [[.5,1.27,[68,91,100]],[.33,1.08,[140,168,184]],[.04,1,[178,204,217]],[-.25,.84,[218,233,238]],[-.49,.47,[226,237,240]]]){
   for(let [t,h,j] of bumps){
    let xx=x+u*t*L,yy=y+v*t*L+(j+dz)*w
    let r=w*k*h*(.5+.5*Math.sin(t*Math.PI))
    g.fillStyle=color(col,R(.94,1.04));g.beginPath();g.ellipse(xx,yy,r*1.37,r*.7,ang,0,Math.PI*2);g.fill()
   }
 }
 for(let i=0;i<L*2.7;i++){
   let t=R(0,1),xx=x+u*t*L+R(-w,w),yy=y+v*t*L+R(-w*1.15,w*.7)
   let r=R(.59,4.2)
   g.fillStyle=R(0,1)<.44?'#b7d1dda9':'#f3f8fbd1';g.fillRect(xx,yy,r,r)
 }
}
function bough(id){
 let kSnow=[.57,.82,.22,.46,.74,.05,.38,.9][id],wide=R(.86,1)
 let bend=R(-18,20)
 let pos=t=>[33+923*t,256+bend*Math.sin(t*Math.PI)+11*Math.sin(t*7.4)]
 let branches=[],count=26+id%3
 for(let i=0;i<count;i++){
  let t=(i+R(0,.68))/(count+2),s=i%2?1:-1
  let [x,y]=pos(t)
  let ang=s*R(.52,1.02)
  let len=Math.min(930*(1.015-t),R(175,287)*Math.pow(1-t,.42)*wide+12)
  branches.push([x,y,ang,len,R(.65,1.04),t])
 }
 function cluster([x,y,ang,L,f,t]){
  let u=Math.cos(ang),v=Math.sin(ang)
  let m=Math.ceil(L/16)
  stroke(x,y,x+L*u,y+L*v,6*f,color([69,55,43],f))
  for(let i=m;i>0;i--){
   let q=i/(m+1),len=R(46,102)*(1-q*.5)*Math.min(1,L/110)
   let a=ang+(i%2?-1:1)*R(.49,1.28)
   let xx=x+q*L*u,yy=y+q*L*v
   if(Math.abs(yy+Math.sin(a)*len-256)>211)continue
   shoot(xx,yy,a,len,2.6,.96,f*R(.87,1.43),q>.47)
   if(R(0,1)<.11+kSnow*.56)snow(xx+Math.cos(a)*12,yy+Math.sin(a)*12,a,len*.74,R(3,10))
  }
  shoot(x+L*.48*u,y+L*.48*v,ang,L*.57,3,1.23,f,true)
  let prob=R(0,1)
  if(prob<kSnow+.08){
   let st=R(.08,.51),length=L*R(.31,.77)
   snow(x+u*L*st,y+v*L*st,ang,Math.min(length,(.96-st)*L),R(7,18)*Math.min(1,L/130))
  }
 }
 for(let a of branches)cluster(a)
 for(let i=0;i<42;i++){
  let t=i/42,[x,y]=pos(t),[x2,y2]=pos(t+1/42)
  stroke(x,y,x2,y2,12-9*t,color([87,68,51],R(.91,1.4)))
 }
 for(let i=0;i<25;i++){
  let t=R(.066,.97),[x,y]=pos(t),s=i%2?-1:1,L=R(47,126)
  cluster([x,y,s*R(.33,1.52),Math.min(L,984-x),R(1.02,1.65),t])
 }
 for(let i=0;i<10;i++){
  let t=R(.14,.91),[x,y]=pos(t)
  if(R(0,1)<kSnow)snow(x,y,R(-.22,.24),R(49,120),R(10,21))
 }
 shoot(877,256,-.11,102,3,1.27,1.46,true)
}
g.lineCap='round'
for(let i=0;i<8;i++){
 g.save();g.translate((i%2)*W,(i>>1)*H);g.beginPath();g.rect(6,7,W-12,H-14);g.clip();bough(i);g.restore()
}
fs.writeFileSync(path.resolve(__dirname,'../../assets/spruce.png'),canvas.toBuffer('image/png'))

