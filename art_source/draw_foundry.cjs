// Foundry map sprites. Run with Node 22.11+ from the project root.
// One texel is half a world unit. Keep the materials free of cast shadows.
const fs = require('node:fs'), z = require('node:zlib')
const out = 'pixel_top/foundry/'
fs.mkdirSync(out,{recursive:true})
let W,H,pixels,seed=73261
const rand = n=>Math.floor((seed=Math.imul(seed,1664525)+1013904223>>>0)*n/4294967296)
const pick = a=>a[rand(a.length)]
const rgb = (r,g,b)=> (Math.max(0,Math.min(255,Math.round(r)))<<16) | (Math.max(0,Math.min(255,Math.round(g)))<<8) | Math.max(0,Math.min(255,Math.round(b)))
const shade = (c,i)=>rgb((c>>16)+i,(c>>8&255)+i,(c&255)+i)
function mix(c,d,t) {
  return rgb((c>>16)*(1-t)+(d>>16)*t,(c>>8&255)*(1-t)+(d>>8&255)*t,(c&255)*(1-t)+(d&255)*t)
}
function start(w,h) {W=w;H=h;pixels=Buffer.alloc((W*4+1)*H)}
function dot(x,y,c,a=255) {
  x=Math.round(x);y=Math.round(y)
  if(x<0||y<0||x>=W||y>=H)return
  const i=y*(4*W+1)+1+4*x
  pixels[i]=c>>16;pixels[i+1]=c>>8;pixels[i+2]=c;pixels[i+3]=a
}
function rect(x,y,w,h,c,a) {
  for(let j=0;j<h;j++)for(let i=0;i<w;i++)dot(x+i,y+j,c,a)
}
function line(x,y,u,v,c,s=1) {
  const n=Math.ceil(Math.max(Math.abs(u-x),Math.abs(v-y),1))
  for(let i=0;i<=n;i++)rect(x+(u-x)*i/n,y+(v-y)*i/n,s,s,c)
}
function path(c,s,...p) {
  for(let i=2;i<p.length;i+=2)line(p[i-2],p[i-1],p[i],p[i+1],c,s)
}
function disc(x,y,r,c,h=r) {
  for(let j=-h;j<=h;j++){
    const dx=Math.round(r*Math.sqrt(1-(j/h)**2))
    rect(x-dx,y+j,dx*2+1,1,c)
  }
}
function chamfer(x,y,w,h,c,d=2) {
  for(let j=0;j<h;j++){
    const dx=Math.max(0,d-j,d+j+1-h)
    rect(x+dx,y+j,w-2*dx,1,c)
  }
}
const ink=0x0a1122, deep=0x162039, shadow=0x202c47, iron=0x384963, steel=0x5a7590,
  silver=0x9bbec6,white=0xe7fff0,rust=0x773e37,copper=0xbd693e,gold=0xf5ad54,lemon=0xffe198,
  teal=0x147988,sea=0x34c2be,mint=0x96fff2,red=0xe45042
function plate(x,y,w,h,c,d=2) {
  chamfer(x,y,w,h,ink,d)
  chamfer(x+1,y+1,w-2,h-2,mix(c,deep,.54),Math.max(d-1,0))
  chamfer(x+1,y+1,w-3,h-4,shade(c,34),Math.max(d-1,0))
  chamfer(x+2,y+2,w-4,h-5,c,Math.max(d-2,0))
}
function bolt(x,y,c=silver) {
  rect(x-1,y-1,3,4,ink)
  rect(x-1,y-1,2,2,c)
  dot(x-1,y-1,shade(c,65))
}
function studs(x,y,w,h,c=silver) {
  for(const u of [x,x+w])for(const v of [y,y+h])bolt(u,v,c)
}
function pipe(x,y,len,r,c,vert=false) {
  const ramp=[ink,mix(c,deep,.3),shade(c,60),shade(c,25),c,mix(c,deep,.33),mix(c,ink,.5),ink]
  for(let i=0;i<r;i++){
    const color=ramp[Math.round(i*7/(r-1))]
    if(vert)rect(x+i,y,1,len,color)
    else rect(x,y+i,len,1,color)
  }
}
function light(x,y,w,c=mint) {
  rect(x-1,y-1,w+2,5,ink)
  rect(x,y,w,3,mix(c,deep,.32))
  rect(x,y,w,2,c)
  rect(x+1,y+1,w-2,1,0xffffea)
}
function louver(x,y,w,h,c=steel) {
  rect(x,y,w,h+1,c)
  rect(x,y,w,h,ink)
  for(let j=1;j<h-1;j+=3){
    rect(x+1,y+j,w-2,1,mix(c,deep,.45))
    rect(x+1,y+j+1,w-2,1,c)
  }
}
function stripes(x,y,w,h,c=gold) {
  rect(x,y,w,h,deep)
  for(let i=0;i<w;i++)for(let j=0;j<h;j++)if((i+j)%9<4)dot(x+i,y+j,c)
}
function cog(x,y,r,c=steel) {
  disc(x,y+1,r+1,ink)
  disc(x,y,r,c)
  disc(x,y,r-2,shadow)
  for(let i=0;i<8;i++) {
    const a=i*Math.PI/4
    line(x,y,x+Math.sin(a)*r,y+Math.cos(a)*r,c,r>6?2:1)
  }
  disc(x,y,Math.ceil(r*.47),ink)
  disc(x,y,Math.ceil(r*.42),shade(c,28))
  disc(x,y,Math.max(1,Math.round(r*.2)),deep)
  rect(x-2,y-r,5,1,shade(c,58))
}
function png(id) {
  function num(i){let b=Buffer.alloc(4);b.writeUInt32BE(i);return b}
  function block(name,b=Buffer.alloc(0)){
    const body=Buffer.concat([Buffer.from(name),b])
    return Buffer.concat([num(b.length),body,num(z.crc32(body))])
  }
  fs.writeFileSync(out+id+'.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
    block('IHDR',Buffer.concat([num(W),num(H),Buffer.from([8,6,0,0,0])])),
    block('IDAT',z.deflateSync(pixels)),block('IEND')]))
}


// Tiles span several metres so identical worn corners don't touch on screen.
const floors={
  toolroom:[0x595366,48,40], hallway:[0x324760,40,60], janitor:[0x396473,24,24],
  archives:[0x55435a,32,32], salvage:[0x584553,40,20], parts:[0x395362,48,40],
  assembly:[0x37506a,60,60], 'motor-test':[0x364761,40,40], fabrication:[0x664755,48,32],
  prototype:[0x425969,40,40], 'rig-test':[0x444467,60,40], dispatch:[0x53505d,40,40],
  packing:[0x67515a,48,32], returns:[0x504053,48,40], staging:[0x414c5b,40,40],
  exit:[0x305865,40,24], lounge:[0x7a5050,80,13], stores:[0x425569,40,40],cell:[0x505064,48,40]
}
for(const [name,[base,tw,th]] of Object.entries(floors)){
  const wood=name==='lounge',metal=['hallway','assembly','rig-test','exit','motor-test','staging'].includes(name)
  const w=tw*Math.ceil(220/tw),h=th*Math.ceil(216/th)
  start(w,h)
  for(let y=0;y<h;y+=th)for(let x=0;x<w;x+=tw){
    const c=shade(base,rand(11)-5), dark=mix(c,ink,metal?.51:.39)
    rect(x,y,tw,th,dark)
    rect(x+1,y+1,tw-1,th-1,c)
    rect(x+1,y+1,tw-1,1,shade(c,15))
    rect(x+1,y+1,1,th-1,shade(c,8))
    rect(x+2,y+th-1,tw-2,1,shade(c,-6))
    for(let j=0;j<tw*th/55;j++){
      const px=x+rand(tw-6)+2,py=y+rand(th-3)+2
      rect(px,py,Math.min(wood?rand(21)+2:rand(6)+1,x+tw-px-1),rand(2)+1,shade(c,rand(12)-6))
    }
    for(let j=0;j<3;j++) {
      const a=x+3+rand(tw-11),b=y+rand(th-6)+3
      rect(a,b,rand(6)+1,1,shade(c,pick([-14,13])))
    }
    if(wood){
      for(let n=0;n<2;n++)dot(x+3,y+3+n*6,dark)
    } else if(metal) {
      for(let u of [x+3,x+tw-4])for(let v of [y+3,y+th-4]){
        rect(u,v,2,3,shade(c,17));rect(u,v,2,2,dark)
      }
      if(!rand(5)) {
        for(let i=0;i<4;i++)line(x+8+i*3,y+5,x+9+i*3,y+3,shade(c,-16))
      }
      if(!rand(7)) {
        rect(x+tw-17,y+th-7,10,4,dark)
        for(let i=1;i<10;i+=2)rect(x+tw-17+i,y+th-7,1,3,shade(c,-3))
      }
      if(name==='hallway'){
        rect(x+1,y+th-4,tw-1,2,shade(c,-5))
        rect(x+8,y+th-5,tw-16,1,shade(c,14))
      }
    }else if(!rand(5)){
      const a=x+4+rand(tw-13)
      path(shade(c,-17),1,a,y+1,a-1,y+4,a+2,y+6,a+1,y+8,a+4,y+12)
      path(shade(c,9),1,a,y+4,a+3,y+6,a+2,y+8)
      rect(a-1,y+1,5,1,shade(c,-14))
    }else if(!rand(4)){
      const a=x+rand(2)*(tw-7)
      for(let i=0;i<6;i++)rect(a+rand(4),y+rand(4),rand(4)+1,rand(3)+1,shade(c,-10))
    }
  }
  png('floor-'+name)
}
// Match the 13-unit collision wall exactly. Each facing uses the same bevel
// as its adjoining corner, including tees and door jambs.
const cap=0x3b5069
const rim=[0x101a2c,0x6c8390,0x4e6579,0x43586f]
const face=[0x08172a,0x15243b,0x19283f,0x1e314b,0x243853,0x14233a,0x597088,0x344862]
for(let k=0;k<3;k++){
  start(144,26)
  rect(0,0,W,H,cap)
  rim.forEach((c,i)=>rect(0,i,W,1,c))
  face.forEach((c,i)=>rect(0,H-1-i,W,1,c))
  // Widely spaced seams stay quiet at the gameplay zoom.
  rect(15,4,1,14,0x2b4159);rect(16,4,1,13,0x485e74)
  rect(15,20,1,4,0x182841)
  for(let x of [11,20]) rect(x,7,2,1,0x293d54)
  for(let i=0;i<12;i++)rect(24+rand(98),4+rand(13),rand(7)+1,1,shade(cap,rand(7)-3))
  if(k!==1) {
    const glass=k===0?0xffbc60:0x7cd8df
    chamfer(54,7,36,10,0x597086,2)
    chamfer(54,6,36,10,0x1b2a41,2)
    chamfer(57,8,30,6,ink,1)
    rect(59,9,26,4,glass)
    rect(59,10,26,1,white)
  }
  png('bay'+k)
}
start(104,104)
for(let mask=0;mask<16;mask++){
  const x=mask%4*26,y=(mask>>2)*26
  for(let v=0;v<26;v++)for(let u=0;u<26;u++){
    const a=Math.min(mask&1?30:v,mask&8?30:u)
    const b=Math.min(mask&2?30:25-u,mask&4?30:25-v)
    dot(x+u,y+v,a<b?(rim[a]??cap):(face[b]??cap))
  }
}
png('column')
start(96,32)
plate(0,3,W,26,shadow)
for(const i of [5,9,13,17,21])rect(0,i,W,2,0x435673)
for(let x of [3,67])stripes(x,11,26,7,0xe29444)
for(let x of [0,78]){plate(x,0,18,32,steel);bolt(x+9,5);bolt(x+9,25);light(x+5,14,8)}
png('threshold')
start(54,32)
plate(0,0,W,H,0x345367)
louver(3,4,38,21,0x527d89)
for(let x of [5,18,36])rect(x,4,2,22,iron)
studs(2,2,49,26)
light(44,6,6)
stripes(43,18,8,5)
png('hatch')


// Storage has a dark sill and a bright latch. Moving handles are separate sprites.
function chest(x,y,w,h,c) {
  plate(x,y+2,w,h-2,shadow,3)
  plate(x,y,w,h-5,c,3)
  rect(x+3,y+3,w-6,1,shade(c,58))
  rect(x+4,y+h-11,w-8,2,mix(c,ink,.38))
  for(let a of [x+3,x+w-8]){
    pipe(a,y+1,h-3,5,iron,true)
    bolt(a+2,y+5)
    dot(a+2,y+h-5,gold)
  }
  const m=x+Math.floor(w/2)
  plate(m-5,y+h-11,10,9,deep,1)
  light(m-3,y+h-8,6,lemon)
}
function tag(x,y) {
  rect(x,y,10,5,ink)
  rect(x+1,y+1,8,3,0xe4c493)
  for(let i=0;i<3;i++)rect(x+2+i*2,y+2,1,2,0x97604d)
}
start(44,26)
chest(0,0,W,H,0xc45034)
rect(14,4,16,5,0x722f32)
pipe(16,5,12,5,iron)
rect(16,10,12,6,0x843830)
for(let i=0;i<3;i++)line(17+i*4,14,19+i*4,11,lemon,2)
rect(10,3,1,7,0xe97c41);rect(33,3,1,7,rust)
png('toolbox')
start(108,40)
chest(0,0,W,H,0x416488)
for(let x of [10,59]){
  plate(x,6,39,22,0x395472)
  louver(x+4,9,31,10,iron)
  rect(x+4,22,18,2,steel)
}
tag(83,21);light(51,8,6,sea)
png('locker-low')
start(44,34)
chest(0,0,W,H,0x466d83)
louver(11,5,22,10,steel);tag(12,17)
png('locker-tall')
start(66,46)
chest(0,0,W,H,0x9f5d38)
for(let x=10;x<56;x+=8) {
  rect(x,5,1,28,0x57313a)
  rect(x+1,5,1,28,0xe28e45)
}
for(let a of [1,-1]){
  line(11,a>0?5:28,50,a>0?28:5,ink,5)
  line(11,a>0?5:28,50,a>0?28:5,0xbd7544,3)
}
tag(42,6)
png('crate')
for(let id of ['safe','electronic-safe']){
  const smart=id!=='safe'
  start(smart?96:50,smart?96:52)
  const n=W/2
  plate(0,0,W,H,iron,5)
  plate(4,4,W-8,H-11,shadow,4)
  studs(4,5,W-9,H-12)
  if(smart){
    plate(16,13,64,67,steel,5)
    rect(22,19,52,55,ink)
    for(let j=0;j<4;j++)for(let i=0;i<3;i++)plate(25+i*16,34+j*10,14,9,j===3?copper:steel,1)
    rect(26,21,44,11,deep)
    for(let j=0;j<6;j++)rect(23,78+j*2,49,1,steel)
  }else{
    disc(n,23,15,ink);disc(n,23,13,steel)
    disc(n,23,12,shadow);cog(n,23,9,gold)
    light(19,40,12,gold)
  }
  png(id)
}
for(const [id,c] of [['sliding-panel',0x578290],['access-panel',0x536096],['hinged-panel',copper]]){
  start(96,14)
  plate(0,0,96,14,c,1)
  for(let x of [3,72])stripes(x,4,21,6,0xe29b4b)
  rect(31,2,35,9,deep)
  light(36,5,25,id==='access-panel'?0xa0caff:lemon)
  for(let x of [26,66])pipe(x,0,14,5,steel,true)
  png(id)
}
for(const [id,w,h] of [['drawer',44,6],['shutter',64,5],['slider',54,5],['vault-leaf',48,7],['tall-leaf',38,7]]){
  start(w,h);pipe(0,0,w,h,id==='drawer'?red:steel)
  for(let x of [1,w-5])rect(x,1,4,h-2,copper)
  png(id)
}
start(16,9)
plate(0,0,16,9,copper,2);rect(3,2,10,2,lemon);rect(4,5,8,1,rust)
png('bar')
start(16,16)
disc(8,8,7,ink);disc(8,8,6,copper);disc(8,7,5,gold);disc(7,6,3,lemon)
png('knob')
start(24,24)
cog(12,12,10,gold)
png('wheel')
start(37,11)
plate(0,0,W,H,iron);pipe(4,2,29,7,gold)
png('pull')
start(20,12)
plate(0,0,W,H,steel);light(4,4,11,mint);rect(16,4,2,4,red)
png('jamb-reader')

function wood(x,y,w,h,c){
  plate(x,y,w,h,c)
  for(let j=y+7;j<y+h-5;j+=7){
    rect(x+2,j,w-4,1,mix(c,ink,.45))
    rect(x+2,j+1,w-4,1,shade(c,24))
  }
  for(let i=0;i<w*h/36;i++){
    let u=x+2+rand(w-14),v=y+2+rand(h-6)
    rect(u,v,rand(10)+2,1,shade(c,rand(43)-21))
  }
}
function bench(w,h,c=0xa96440) {
  plate(2,7,w-4,h-7,iron,3)
  for(let x=6;x<w-12;x+=20)plate(x,h-12,17,10,shadow)
  wood(0,0,w,h-6,c)
  for(let x of [1,w-7]){
    rect(x,2,6,h-10,iron)
    bolt(x+2,4)
    bolt(x+2,h-12)
  }
}
function paper(x,y,w=14,h=17) {
  rect(x-1,y+1,w+2,h,deep)
  rect(x,y,w,h,0xc49369)
  rect(x,y,w-1,h-1,0xffe7af)
  rect(x+2,y+2,w-7,2,rust)
  for(let i=6;i<h-2;i+=3) rect(x+2,y+i,w-4-rand(3),1,0xa77359)
}
function spool(x,y,r){
  disc(x,y+4,r,ink);disc(x,y+2,r,0x5f3741)
  disc(x,y,r,ink);disc(x,y,r-1,0xb47047)
  for(let i=r-3;i>4;i-=3){
    disc(x,y,i,0x8e4835);disc(x,y,i-1,0xe59d57)
    rect(x-3,y-i,6,1,lemon)
  }
  disc(x,y,Math.round(r*.36),iron);disc(x,y,Math.round(r*.26),ink)
  for(let i of [-1,1])for(let j of [-1,1])bolt(x+i*r*.59,y+j*r*.59,gold)
}
function flasks(x,y,c=teal) {
  plate(x,y,10,14,c)
  rect(x+2,y-2,6,4,steel)
  rect(x+2,y+6,6,3,lemon)
  rect(x+2,y+2,1,5,silver)
}
function lamp(x,y){
  disc(x,y+1,6,ink,4);disc(x,y,5,copper,3)
  pipe(x-2,y-16,16,5,iron,true)
  line(x,y-13,x+8,y-20,ink,3);line(x,y-13,x+8,y-20,steel)
  disc(x+10,y-14,6,lemon,4)
  disc(x+10,y-14,4,white,3)
  disc(x+10,y-17,8,ink,5)
  disc(x+10,y-18,7,teal,4);rect(x+7,y-21,6,2,sea)
  rect(x+1,y-16,18,3,0x123749)
}
function terminal(x,y,w,h,c=mint) {
  plate(x,y,w,h,iron)
  rect(x+3,y+3,w-6,h-7,ink)
  for(let j=4;j<h-5;j++) {
    rect(x+4,y+j,w-8,1,mix(c,ink,.42+j*.22/h+(j%3===0?.11:0)))
    let u=Math.floor((h-j)*.56)
    if(u<w-12)rect(x+4+u,y+j,4,1,mix(c,ink,.4))
  }
  let v=y+Math.floor(h*.45)
  for(let i=5;i<w-6;i++){
    const t=Math.max(y+5,Math.min(y+h-7,v+rand(7)-3))
    line(x+i,v,x+i+1,t,c);v=t
  }
  rect(x+6,y+h-4,4,1,c)
  rect(x+w-8,y+h-4,2,1,gold)
}
function motor(cx,cy,r,c=sea) {
  disc(cx,cy+3,r+3,ink)
  disc(cx,cy+1,r+2,iron)
  disc(cx,cy,r+1,silver)
  disc(cx,cy,r,deep)
  for(let i=0;i<12;i++){
    let a=i*Math.PI/6,b=a+.4,d=Math.round(r*.80)
    line(cx+d*Math.sin(a),cy+d*Math.cos(a),cx+d*Math.sin(b),cy+d*Math.cos(b),c,2)
  }
  disc(cx,cy,r*.61|0,ink)
  disc(cx,cy,r*.52|0,steel)
  disc(cx,cy,r*.43|0,deep)
  disc(cx,cy,r*.32|0,c)
  disc(cx-1,cy-1,r*.20|0,white)
}


const furniture=JSON.parse(fs.readFileSync("layout.json")).furniture_sizes
Object.assign(furniture,{cart:[28,14],rack:[28,15],divider:[28,13],'sorting-table':[32,20]})
for(const [id,[sx,sy]] of Object.entries(furniture)) {
  start(sx*3,sy*3)
  const cx=Math.floor(W*.5),cy=Math.floor(H*.5)
  switch(id){
    case 'stool':
      for(const x of [4,17])rect(x,10,4,13,deep)
      disc(12,12,11,ink,9);disc(12,10,11,iron,9);disc(12,9,10,rust,8)
      disc(12,8,10,0xc67344,7);disc(12,8,8,0xe9a35c,5)
      rect(6,5,7,1,lemon);rect(9,10,10,1,0xcb7141)
      for(let x of [6,16]){rect(x,14,3,6,ink);rect(x,15,2,4,steel);dot(x,15,lemon)}
      break
    case 'nightstand':
      wood(0,0,W,H,0xa75e40)
      disc(14,18,11,0x632e2c,8);disc(14,17,9,copper,7)
      disc(14,15,8,rust,6);disc(14,14,7,lemon,6);disc(14,14,5,0xfffbe6,4)
      for(let i of [-1,1])rect(14+i*5,10,1,10,0x985038)
      disc(14,9,6,0x803c2e,3);disc(14,8,5,copper,2)
      rect(12,5,4,2,lemon);rect(6,23,16,1,0xe69849);break
    case 'cot':
      plate(1,0,W-2,H,steel)
      plate(4,4,W-8,H-10,0xd8986b)
      chamfer(6,6,W-12,21,0xbe8561,4)
      chamfer(7,5,W-14,18,0xffd9a2,4)
      chamfer(9,6,W-19,12,0xffefc8,3)
      chamfer(4,23,W-8,65,0x285569,3)
      chamfer(5,23,W-13,60,0x318890,3)
      for(let y of [28,73])rect(6,y,32,3,0x73beb0)
      for(let i=0;i<7;i++){
        let x=i%2?38:5, y=33+6*i, end=i%2?x-12:x+8
        line(x,y,end,y+4,0x2c737b,2);line(x,y-1,end,y+4,0x449891)
      }
      for(let x of [6,9,35])rect(x,30,1,43,0x63b1a6)
      rect(6,78,30,2,0x297782)
      rect(4,22,W-9,6,0x9ed5bb);rect(6,23,W-15,2,white)
      pipe(1,85,W-2,7,steel);studs(3,4,38,85,gold);break
    case 'wire-spool':spool(cx,cy-2,21);break
    case 'workbench':case 'sorting-table':
      bench(W,H)
      rect(17,4,W-38,H-16,deep)
      rect(18,5,W-40,H-18,0x245262)
      for(let i=20;i<W-24;i+=5)rect(i,6,1,2,0x66a588)
      if(id==='sorting-table'){paper(W-19,7,10,18);light(7,H-8,15);break}
      { // socket wrench and screwdriver
        const x=27
        line(x,24,x+10,13,ink,6);line(x,24,x+10,13,steel,5);line(x,24,x+10,13,silver,2)
        disc(x+12,15,5,silver);disc(x+14,13,3,0x245262)
        disc(x+1,26,4,iron);disc(x+1,26,2,deep)
      }
      line(40,10,56,25,ink,3);line(40,10,56,25,silver)
      line(47,17,54,24,ink,5);line(47,17,54,24,red,4);line(48,17,55,24,0xff9d58)
      for(let x of [43,60,78])bolt(x,27,steel)
      spool(69,18,10);flasks(87,8,red)
      rect(11,36,80,2,0x6c3335)
      for(let x of [12,40,68]){plate(x,37,24,8,iron);rect(x+7,39,10,2,copper)}
      lamp(9,24);break
    case 'tea-table':case 'reader-desk':case 'packing-bench':
      bench(W,H);paper(cx-6,7,15,19)
      if(id==='reader-desk') {
        paper(cx+10,5,16,20)
        for(let i=0;i<3;i++)plate(W-20,6+i*6,10,6,[teal,copper,rust][i],1)
        lamp(9,26)
      }else if(id==='tea-table'){
        disc(16,16,9,rust);disc(16,14,8,lemon);disc(16,14,5,0x864237)
        rect(22,13,4,3,lemon);flasks(W-20,12,sea)
      }else {spool(21,15,11);chest(58,3,27,29,copper)}
      break
    case 'monitor-console':case 'scope':
      plate(0,7,W,H-7,iron,4)
      for(let i=0;i<3;i++){
        let w=Math.floor((W-12)/3)
        terminal(4+i*(w+2),1,w,cy+2,i===1?mint:0x53adf4)
      }
      plate(4,cy+4,W-8,cy-6,shadow)
      for(let x=11;x<cx;x+=5)for(let j=0;j<2;j++)rect(x,cy+9+j*4,3,2,silver)
      for(let i=0;i<(W>80?4:2);i++)light(cx+5+i*10,cy+10,6,i%2?gold:mint)
      break
    case 'test-platform':case 'robot-jig':case 'motor-stand':case 'prototype':
      plate(0,4,W,H-4,steel,6)
      plate(4,3,W-8,H-8,iron,6)
      for(let i=0;i<4;i++)pipe(8,cy-18+i*9,W-16,7,shadow)
      studs(6,8,W-13,H-18)
      stripes(10,H-15,W-20,5,copper)
      for(const i of [-1,1]){
        let x=cx+i*(cx-17)
        plate(x-8,cy-14,17,24,0xce6d39)
        louver(x-5,cy-10,10,8,rust)
        light(x-5,cy+2,10,lemon)
      }
      if(id==='test-platform'){
        motor(cx,cy-3,26,0x62deff);terminal(6,7,25,18)
      }else if(id==='robot-jig'){
        motor(cx,cy-1,21)
        for(let x of [cx-36,cx+17]){
          pipe(x,cy-4,20,9,gold);bolt(x+9,cy)
        }
      }else if(id==='motor-stand'){
        motor(cx,cy-4,17,gold);pipe(7,H-14,W-14,6,rust)
      }else {
        plate(cx-16,4,32,H-10,0x5396a6,7);terminal(cx-12,7,24,17)
        cog(cx,36,9,copper)
      }
      break
    case 'rotor-tray':case 'parts-bins':case 'offcut-basket':case 'salvage':
      plate(0,1,W,H-1,0x456075)
      for(let i=5;i<W-17;i+=22){
        rect(i,5,20,H-12,deep)
        for(let y=13;y<H-14;y+=15){
          if(id==='offcut-basket')pipe(i+3,y-7,15,13,pick([red,gold,teal]),true)
          else cog(i+10,y,id==='rotor-tray'?9:6,pick([steel,copper,steel,gold]))
        }
      }
      if(id==='salvage'){pipe(4,5,W-8,6,copper);spool(W-24,26,13)}
      break
    case 'wash-sink':
      plate(1,5,W-2,H-5,silver);plate(8,9,W-16,H-17,iron)
      rect(12,14,W-24,11,teal)
      rect(14,16,18,2,sea);disc(cx,22,4,deep)
      pipe(cx-3,0,15,7,steel,true);pipe(cx-18,1,36,7,steel)
      for(let x of [cx-16,cx+15])disc(x,5,3,x<cx?red:sea)
      break
    case 'clean-stores':case 'mop-cart':
      plate(2,6,W-4,H-7,teal)
      for(let i=0;i<3;i++)flasks(6+i*13,10,[gold,teal,red][i])
      if(id==='mop-cart'){
        line(5,H-5,W-4,2,ink,5);line(5,H-5,W-4,2,copper,3)
        disc(10,H-10,10,silver,8);disc(10,H-10,6,steel,5)
      }else{chest(5,26,41,22,steel)}
      break
    case 'sewing-bench':
      bench(W,H);plate(14,3,49,31,0x637b86)
      plate(22,6,36,14,0xe0b688)
      plate(43,8,15,21,0xba8a67)
      rect(25,18,2,8,lemon);pipe(21,24,17,5,steel)
      for(const x of [65,73])pipe(x,6,23,8,x===65?red:teal,true)
      break
    case 'file-rack':case 'rack':case 'roll-rack':case 'pipe-bundle':case 'flat-cartons':
      plate(0,1,W,H-1,iron)
      for(let x=5;x<W-12;x+=10){
        let c=id==='pipe-bundle'?pick([copper,steel,silver]):pick([0xa35641,0x8a6578,0xd59862,0x367e87])
        if(id==='file-rack'||id==='rack'){
          const n=x%7
          rect(x,5+n,9,H-14-n,c);rect(x,5+n,1,H-15-n,shade(c,29))
          rect(x,9+n,8,4,lemon);rect(x+2,10+n,5,1,0xaf7052)
          rect(x,15+n,7,1,deep);rect(x+3,H-14,3,3,shadow)
        }else if(id==='flat-cartons')rect(x,5,9,H-9,0xa7734e)
        else pipe(x,3,H-8,10,c,true)
      }
      pipe(0,H-10,W,8,steel);studs(3,5,W-7,H-12)
      break
    case 'conveyor':case 'scale':
      plate(0,1,W,H-1,steel)
      if(id==='conveyor'){
        for(let i=4;i<W-7;i+=8)pipe(i,5,H-14,8,steel,true)
        stripes(6,H-10,W-12,5)
      }else{
        plate(4,4,W-8,H-12,iron);terminal(14,17,29,24)
      }
      break
    case 'folded-cloths':
      for(let i=0;i<3;i++)plate(i*2,16-i*7,W-i*4,19,[rust,teal,0xd4947e][i],4)
      rect(11,5,W-20,2,lemon);break
    case 'record-bundles':
      plate(0,2,W,H-2,0x604346)
      for(let i=0;i<3;i++){
        let x=3+i*21, y=i===1?1:4
        paper(x,y,18,26)
        rect(x+7,y-1,2,28,rust);rect(x-1,y+14,20,2,copper)
        rect(x+6,y+13,4,4,0xa34a36);rect(x+7,y+13,2,2,red)
      }
      break
    case 'pallet':case 'divider':
      wood(0,0,W,H,0x996046)
      for(let i=6;i<W-7;i+=11){rect(i,4,4,H-9,deep);rect(i+4,4,1,H-10,0xf7aa5a)}
      if(id==='divider')stripes(4,8,W-8,H-16)
      break
    case 'carton-stack':case 'stack':case 'return-cage':case 'cart':case 'scrap-stack':
      plate(1,4,W-2,H-4,iron)
      for(let i=3;i<W-16;i+=23){
        const x=i,y=2+rand(6)
        plate(x,y,22,H-10,0xc37c4f);rect(x+8,y+1,6,H-15,lemon);tag(x+3,y+9)
      }
      if(id==='return-cage'||id==='cart'){
        for(let x=1;x<W-5;x+=14)pipe(x,8,H-10,6,iron,true)
        pipe(0,H-13,W,7,steel);pipe(0,6,W,6,steel)
      }
      break
    default:throw Error(id)
  }
  png(id)
}


// Light masks are tinted and added in world space, below the sight layer.
start(192,192)
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  let d=Math.hypot(x-96,y-96)/96
  if(d<1)dot(x,y,0xffffff,Math.round(255*(1-d*d)**3*(.44+.56*Math.exp(-d*6))))
}
png('halo')
start(100,80)
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  let d=Math.hypot(Math.max(0,Math.abs(x-50)-34),Math.max(0,Math.abs(y-40)-24))/16
  if(d<1)dot(x,y,0x03071e,Math.round(161*(1-d*d)**2))
}
png('shade')
start(96,24)
for(let i=0;i<28;i++){
  let x=rand(87),y=rand(18),v=rand(7)+2
  rect(x,y+2,v,2,deep,167);rect(x,y,v-1,2,pick([iron,steel,0x965647,0x3c6565]))
}
png('chips')
start(96,24)
for(let i=0;i<17;i++){
  let x=rand(85),y=rand(19)
  rect(x,y,rand(8)+2,rand(4)+1,0x0b2034,110)
}
for(let i=0;i<13;i++)rect(rand(78),rand(18)+2,rand(10)+3,1,0x7ededf,85)
png('damp')
start(104,26)
for(let i=0;i<3;i++)path(0xd99c52,3,3+i*11,3,11+i*11,12,3+i*11,21)
const chars=['111101101101111','010110010010111','111001111100111','111001111001111','101101111001001','111100111001111','111100111101111','111001001001001','111101111101111','111101111001111']
for(let i=0;i<2;i++)for(let k=0;k<15;k++)if(chars[i][k]==='1')rect(43+i*19+k%3*4,3+Math.floor(k/3)*4,4,4,0xe7c392)
for(let i=0;i<5;i++)rect(88+i*3,4,1,17,0xc0ccbb)
for(let i=0;i<90;i++)rect(rand(W),rand(H),rand(5)+1,1,ink,0)
png('number')

// Worn floor paint, kept under the heavy machinery and its shadow.
start(138,108)
for(let side of [-1,1])for(let edge of [-1,1]){
  const x=side<0?3:W-4,y=edge<0?3:H-4
  line(x,y,x-side*22,y,0xf9b76b,3)
  line(x,y,x,y-edge*22,0xf9b76b,3)
  for(let i=0;i<32;i++)rect(x-side*rand(24),y+rand(3),rand(2)+1,1,0,0)
  for(let i=0;i<18;i++)rect(x+rand(3),y-edge*rand(24),1,rand(2)+1,0,0)
}
for(let i=0;i<8;i++)line(43+i*7,H-7,40+i*7,H-3,0xf9b76b,2)
png('paint')
