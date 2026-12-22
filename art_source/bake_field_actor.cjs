// node art_source/bake_field_actor.cjs
// Grid cells are 40 x 52. The origin in each drawing is the centre of the crown.
const fs = require('node:fs'), path = require('node:path'), z = require('node:zlib');
const W=40,H=52, frames=[];
const inks = {
  edge:'1b1830', hairline:'584075', dark:'7861ac', shade:'9d83cf', lilac:'c4a6f4',
  light:'dfc5ff', shine:'f9ecff', skin:'ffdbbf', blush:'ea928e', ear:'c7777a',
  blue:'358ed2', ice:'86f3ff', white:'fffaf0', gold:'ffcb50', copper:'c57936', lemon:'fff399',
  boot:'34314f', cuff:'544e84', coat:'6356b2', silk:'9387ec', gem:'40ddd8',
  shadow:'342e40', cloth:'544958', sheen:'88707a', trim:'9b99e8', wine:'792c45', ruby:'e05265', steel:'bec7df'
};
let grid, ox, oy, dir;
function origin(x=0,y=0,s=1) {ox=W/2+x;oy=y;dir=s}
function dot(c,x,y){
  const col=x*dir+ox, row=y+oy;
  if(col<0||col>=W||row<0||row>=H||!inks[c])throw Error('Invalid pixel in frame '+frames.length);
  grid[row][col]=c
}
function rect(c,x,y,w,h){for(let j=0;j<h;j++) for(let i=0;i<w;i++)dot(c,x+i,y+j)}
function line(c,...p){
  for(let i=2;i<p.length;i+=2){
    let x=p[i-2],y=p[i-1],a=p[i]-x,b=p[i+1]-y,n=Math.max(1,Math.abs(a),Math.abs(b));
    for(let k=0;k<=n;k++)dot(c,Math.round(x+a*k/n),Math.round(y+b*k/n))
  }
}
function fill(c,...pairs){
  const ys=pairs.filter((_,i)=>i%2);
  for(let y=Math.min(...ys);y<=Math.max(...ys);y++){
    let crossings=[];
    for(let i=0;i<pairs.length;i+=2){
      let j=(i+2)%pairs.length,a=pairs[i+1],b=pairs[j+1];
      if((y<a)!=(y<b))crossings.push(pairs[i]+(y-a)*(pairs[j]-pairs[i])/(b-a))
    }
    crossings.sort((a,b)=>a-b);
    for(let i=0;i<crossings.length;i+=2)for(let x=Math.ceil(crossings[i]);x<=crossings[i+1];x++)dot(c,x,y)
  }
  line(c,...pairs,pairs[0],pairs[1])
}
function star(x,y){
  origin(x,y);
  fill('copper',0,-4,1,-1,4,-1,2,1,2,3,0,2,-3,3,-2,1,-4,-1,-1,-1);
  fill('gold',0,-3,1,-1,3,-1,1,0,2,2,0,1,-2,2,-1,0,-3,-1,-1,-1);
  line('lemon',-2,-1,0,0,0,-2);dot('white',0,0);dot('gold',0,-3);dot('gold',2,2);dot('gold',-2,2)
}
function eye(x,y){
  rect('edge',x,y,3,4);
  rect('blue',x,y+1,2,3);
  rect('ice',x,y+3,2,1);
  dot('white',x,y+1);dot('blue',x+2,y+2);dot('white',x+1,y+3);
  line('hairline',x-1,y-2,x+1,y-2)
}
function head(view,x,y){
  if(baseRow)heads.push([view,x,y]);
  origin(x,y);
  fill('shade',-12,14,-12,7,-10,3,-6,0,-3,-1,4,-1,8,1,11,4,12,8,12,14,10,18,5,19,-7,19,-10,18);
  fill('lilac',-11,12,-11,6,-9,3,-5,0,4,0,8,2,11,6,11,11,8,14,1,15,-9,14);
  fill('light',-10,7,-8,4,-5,2,-2,1,3,1,7,3,9,6,4,4,0,3,-6,5);
  line('shade',-1,3,1,4,3,7);
  line('light',0,4,-2,6,-3,9);
  line('shine',-7,6,-6,5,-6,7,-4,6);dot('shine',-3,6);
  line('shine',5,6,6,7,7,7);dot('light',9,7);line('light',-10,8,-10,10);
  if(view===2){
    fill('dark',-11,12,-6,16,-2,17,7,14,11,11,10,18,3,21,-7,20);
    fill('shade',-9,11,-7,13,0,15,7,12,9,10,7,16,2,18,-6,16);
    line('lilac',-8,10,-6,14,-5,14);line('lilac',0,9,0,13,1,15);
    line('light',4,7,6,10,6,13);line('hairline',-7,19,-4,17,-3,15);
    star(x+10,y+10);return
  }
  const side=view===1;
  fill('blush',side?0:-8,10,9,9,side?11:8,16,side?8:4,19,side?3:-4,19,side?-1:-8,16);
  if(side){
    fill('skin',0,13,3,9,9,11,11,14,11,16,8,18,3,18,0,16);
    eye(5,12);dot('edge',4,12);line('blush',4,16,7,16);dot('ear',9,17);
    fill('dark',-7,12,-4,11,0,8,2,12,1,17,-2,21,-1,16,-5,17);
    fill('lilac',-7,11,-4,9,0,7,1,13,-1,17,0,13,-4,16);
    line('light',-3,10,-3,12,-5,15);line('shade',5,8,9,12,10,12);
    fill('lilac',2,6,6,7,9,11,6,10,4,9,3,13);
    dot('shine',5,8);star(x-5,y+11)
  }else{
    fill('skin',-8,12,6,10,8,13,8,16,6,18,3,19,-3,19,-6,18,-8,16);
    eye(-5,12);eye(3,12);dot('edge',-6,12);dot('edge',6,12);
    line('blush',-7,16,-4,16);line('blush',4,16,7,16);dot('ear',0,17);
    fill('shade',-7,9,1,7,4,9,1,14,0,12,-1,11,-4,10,-7,13);
    fill('lilac',-6,8,0,6,4,8,1,13,1,9,-2,11,-2,9,-5,10);
    line('light',1,8,1,10);line('light',4,8,6,10);
    for(let s of [-1,1]){
      origin(x,y,s);line('dark',8,11,8,16,10,19);line('light',9,11,9,15,10,17)
    }
    star(x-9,y+10)
  }
}
function hair(view,x,y,end,sway,seated=false){
  origin(x,y);
  const side=view===1, lean=side?(seated?-2:-3):sway;
  const left=-11+lean,right=(side?1:11)+lean;
  fill('dark',-11,11,side?2:11,11,right,end-3,right-2,end,right-3,end-2,lean,end-1,left+4,end-2,left+2,end,left,end-2);
  fill('shade',-9,11,-5,13,left+4,end-2,left+1,end-3);
  line('lilac',-9,14,left+1,end-4);
  line('hairline',-6,17,left+4,end-1);
  if(!side){
    fill('shade',6,13,9,11,right-1,end-2,right-4,end-1);
    line('lilac',9,14,right-1,end-5);
    line('hairline',6,17,right-4,end-2)
  }
  if(view===2){
    fill('shade',-7,15,7,15,6+lean,end-3,lean,end-2,-6+lean,end-2);
    line('lilac',-5,18,-5+lean,end-4);line('dark',3,17,3+lean,end-3);
    line('light',6,15,6,19);line('dark',-1,18,-1+lean,end-2)
  }
}
function suit(x,y,h,side){
  origin(x,y);
  fill('shadow',-5,1,4,1,5,4,4,h-3,5,h-1,3,h,-4,h,-5,h-1,-4,h-3);
  fill('cloth',-4,3,3,3,4,5,2,h-3,3,h-1,-3,h-1,-3,6);
  line('sheen',side?2:-3,5,side?3:-2,5);
  line('shadow',-3,h-3,-2,h-3)
}
function sleeve(x,y,s,reach){
  origin(x,y,s);
  fill('edge',-2,0,1,0,2,3,reach+1,7,reach-2,7,-2,4);
  line('cloth',0,1,0,3,reach,6);
  line('sheen',0,3,reach,5);
  rect('cloth',reach-1,6,2,2)
}
function leg(x,y,s,len,step){
  origin(x,y,s);
  fill('edge',-2,0,1,0,1+step,len-2,2+step,len-1,2+step,len,-2+step,len);
  line('cloth',-1,1,step-1,len-2);line('shadow',0,1,step,len-2);
  line('sheen',-1,3,Math.round(step/2)-1,5);
  rect('cloth',step-1,len-1,3,1)
}
// Keep the original first 13 columns for callers that select frames directly.
// Each row combines the two independent equipment flags. Accessories follow the four body rows.
function bands(x,y,w){
  origin(x,y);
  rect('edge',-w,0,2*w+1,3);
  rect('wine',-w,0,2*w+1,2);
  rect('ruby',-w+1,0,2*w-1,1);
  rect('steel',-1,0,2,2);dot('white',-1,0)
}
function folded(view,x,y){
  if(view===1){
    origin(x,y);
    fill('edge',-5,1,-9,5,-8,10,-5,12,-3,10,-4,6,-2,2);
    line('cloth',-5,2,-7,5,-6,9);line('sheen',-5,2,-6,3);
    line('ruby',-8,7,-4,6);rect('cloth',-7,10,2,2);
    return
  }
  if(view===2){
    for(const s of [-1,1]){
      origin(x,y,s);
      fill('edge',1,6,6,3,7,6,2,10,0,9);
      line('cloth',6,5,2,8);line('sheen',5,5,4,6);
      rect('cloth',0,9,2,2)
    }
    bands(x,y+7,2)
  }else{
    bands(x,y+5,5)
  }
}
function pairedLegs(x,y,len,step,side){
  const span=side?1:2;
  for(const s of [-1,1])leg(x+s*span,y,s,len+(step*s>0?-1:0),side?step:0);
  bands(x,y+len-4,side?3:4)
}
function stand(view,step,arms,legs,jump=false){
  const side=view===1, y=step?8:9;
  if(view!==2)hair(view,side?-1:0,y,28,step);
  if(jump){
    if(legs)pairedLegs(0,y+23,9,0,side);
    else for(const s of [-1,1])leg(3*s,y+23,s,side&&s>0?7:8,side?-4*s:2)
  }else if(legs)pairedLegs(0,y+23,10,step,side);
  else if(side){
    leg(2,y+23,1,9,-3*step);leg(-1,y+23,1,10,3*step)
  }else{
    for(let s of [-1,1])leg(3*s,y+23,s,9+s*step,step?1:0)
  }
  suit(0,y+16,10,side);
  if(!arms){
    if(!side)sleeve(6,y+17,1,jump?4:1);
    sleeve(side?-2:-6,y+17,-1,jump?4:side?step*3:1)
  }
  if(view===2)hair(view,0,y,29,step);
  if(arms)folded(view,0,y+17);
  head(view,0,y)
}
function crouchSide(step,arms,legs){
  const y=10;
  hair(1,step,y,27,step,true);
  // Ground the far foot while the near leg folds back under the hip.
  const stride=legs?step:3*step;
  if(!legs){
    origin(-stride,step<0?-1:0);
    fill('edge',-2,36,5,35,6,37,3,40,6,41,6,42,-1,42,0,39);
    line('shadow',4,37,1,40);rect('shadow',0,41,5,1)
  }
  origin();
  fill('edge',-4,28,4,29,2,34,-2,38,-8,38,-8,35);
  fill('shadow',-3,29,3,30,1,34,-4,37,-7,36);
  fill('cloth',0,29,3,30,1,34,-5,36,-4,34);line('sheen',1,30,2,31);
  const knee=8+step,heel=3+stride,foot=step>0&&!legs?41:42;
  fill('edge',knee-2,35,knee+2,36,heel+2,foot-2,heel+5,foot-1,heel+5,foot,heel-1,foot,heel-1,foot-2);
  line('shadow',knee+1,36,heel+2,foot-2);
  fill('edge',-7,35,-2,35,knee-2,33,knee+1,33,knee+2,35,knee+1,36,-1,39,-6,39,-8,37);
  fill('cloth',-6,36,-1,36,knee-2,34,knee,34,knee+1,35,knee,36,-2,38,-6,37);
  line('sheen',2,36,knee-1,34,knee,34);line('edge',0,34,knee,33);
  fill('cloth',knee-1,37,knee+1,37,heel+2,foot-2,heel,foot-2);
  line('sheen',knee,37,heel+2,foot-2);
  rect('cloth',heel,foot-1,5,2);
  line('sheen',heel+2,foot-1,heel+4,foot-1);
  if(legs)bands(heel+2,38,2);
  origin();
  if(arms){
    fill('edge',-4,29,-9,33,-11,38,-9,39,-7,37,-6,34,-2,31);
    line('cloth',-4,30,-8,33,-9,37);rect('cloth',-10,37,2,2);line('sheen',-6,31,-7,32);
    line('wine',-10,35,-7,36);line('ruby',-10,34,-7,35);dot('steel',-9,35)
  }else{
    const hand=knee+3;
    fill('edge',-3,28,0,29,1,32,knee,31,hand+1,33,hand+1,36,hand-1,36,knee,33,0,35,-3,33);
    line('cloth',-2,29,-1,33,knee,32,hand,34,hand,35);
    line('sheen',-2,30,-1,33,2,33);dot('sheen',hand-1,33)
  }
  head(1,step,y)
}
function crouch(view,step,arms,legs){
  if(view===1)return crouchSide(step,arms,legs);
  if(view===0)hair(view,0,12,26,step,true);
  suit(0,28,10,false);
  for(const s of [-1,1]){
    const lift=step*s>0?1:0;
    origin(legs?0:step, -lift,s);
    const k=legs?3:6;
    fill('edge',k-3,35,k-2,32,k+2,32,k+3,34,k+2,38,k+3,42,k-3,42,k-2,38);
    rect('cloth',k-2,34,5,3);rect('sheen',k-1,33,3,1);
    rect('shadow',k-1,37,3,3);
    rect('cloth',k-2,40,5,2);rect('sheen',k+1,40,2,1)
  }
  if(legs)bands(0,38,5);
  if(view===2)hair(view,0,12,25,step);
  if(arms)folded(view,0,29);
  else for(const s of [-1,1])sleeve(6*s,29,s,step*s+2);
  head(view,0,12)
}
function sit(view,arms,legs){
  const side=view===1,x=side?-3:0,y=12;
  if(view!==2)hair(view,x,y,24,0,true);
  suit(x,y+15,9,side);
  // Both feet rest together. The ankle band changes only the overlay.
  if(side){
    origin();
    fill('edge',-6,33,0,32,4,29,7,29,12,36,15,36,15,39,9,39,5,34,0,39,-6,39);
    fill('cloth',-5,34,0,33,4,30,6,30,10,36,9,37,5,33,0,38,-4,38);
    line('sheen',1,33,4,31,6,31);line('shadow',0,36,5,33);
    rect('cloth',10,37,5,2);line('sheen',12,37,13,37);
    if(!arms)sleeve(-7,30,-1,2);
    if(legs)bands(9,34,2)
  }else{
    if(!arms)for(const s of [-1,1])sleeve(6*s,30,s,4);
    if(view===2){
      // The knees are hidden behind the torso from the rear.
      origin();rect('shadow',-6,34,13,5);rect('cloth',-4,37,9,2);
      hair(view,0,y,24,0,true)
    }else{
      for(const s of [-1,1]){
        origin(0,0,s);
        fill('edge',0,32,2,30,4,30,5,32,5,39,4,40,0,40);
        fill('cloth',1,32,2,31,4,31,4,34,3,37,1,37);
        rect('sheen',2,32,2,1);rect('shadow',1,35,4,3);
        rect('cloth',1,38,4,2);rect('sheen',2,38,2,1)
      }
      if(legs)bands(0,35,5)
    }
  }
  if(arms)folded(view,x,28);
  head(view,x,y)
}
function lie(arms,legs){
  hair(0,0,5,27,0);
  for(let s of [-1,1]){
    leg((legs?2:3)*s,30,s,14,0);
    origin(legs?-s:0,0,s);rect('cloth',2,32,3,6);line('sheen',2,33,2,36);
    rect('shadow',2,40,3,4);
    fill('shadow',2,42,4,41,5,43,5,44,3,45);line('cloth',3,42,4,43);
    if(arms)continue;
    origin(0,0,s);
    fill('edge',5,24,7,24,12,31,10,32,6,29);
    line('cloth',6,25,9,28,11,30);line('sheen',7,25,9,27);
    fill('cloth',10,30,11,30,12,32,11,32,10,31)
  }
  suit(0,22,11,false);
  if(legs){bands(0,34,4);bands(0,39,4)}
  if(arms)folded(0,0,23);
  head(0,0,5);
}
function frame(draw,outline=true){
  grid=Array.from({length:H},()=>Array(W).fill(null));
  draw();
  if(outline)for(let y=0;y<H;y++)for(let x=0;x<W;x++){
    if(grid[y][x])continue;
    if([grid[y-1]?.[x],grid[y+1]?.[x],grid[y][x-1],grid[y][x+1]].some(v=>v&&v!=='outline'))grid[y][x]='outline'
  }
  frames.push(grid)
}
inks.outline=inks.edge;
const heads=[];
let baseRow=true;
function drawRow(arms,legs){
  for(const step of [0,1,-1])for(let v=0;v<3;v++)frame(()=>stand(v,step,arms,legs));
  for(let v=0;v<3;v++)frame(()=>sit(v,arms,legs));
  frame(()=>lie(arms,legs));
  for(const step of [0,1,-1])for(let v=0;v<3;v++)frame(()=>crouch(v,step,arms,legs));
  for(let v=0;v<3;v++)frame(()=>stand(v,0,arms,legs,true))
}
drawRow(false,false);
baseRow=false;
for(let row=1;row<4;row++)drawRow(row&1,row&2);
const columns=heads.length;
// Accessory layers use the head origin captured while drawing each base pose.
const overlays=['cloth','bit','ball','harness','mask','collar'];
for(const layer of overlays)for(const [view,x,y] of heads)frame(()=>{
  if(view===2)return;
  origin(x,y);
  const side=view===1, cx=side?9:0;
  if(layer==='collar'){
    rect('wine',side?0:-4,20,side?6:9,2);
    rect('ruby',side?1:-3,20,side?5:7,1);dot('steel',side?5:0,21)
  }else if(layer==='mask'){
    rect('edge',side?2:-7,12,side?9:15,4);
    line('shadow',side?2:-7,13,side?9:7,13);
    dot('sheen',side?8:-5,13)
  }else if(layer==='cloth'){
    rect('trim',side?2:-6,17,side?8:13,1);
    rect('light',cx-2,16,5,3);rect('white',cx-2,16,5,2);dot('shine',cx-1,18)
  }else{
    rect('edge',side?2:-6,17,side?8:13,1);
    if(layer==='bit'){
      rect('steel',cx-2,17,5,1);dot('edge',cx-2,18);dot('edge',cx+2,18);
      return
    }
    if(layer==='harness'){
      if(side)line('edge',2,-1,5,6,7,10,3,17);
      else line('edge',0,-1,0,11,-6,17,0,11,6,17)
    }
    rect('wine',cx-1,16,3,3);rect('ruby',cx-1,16,2,2);dot('white',cx,16)
  }
},false);
function u32(i){const b=Buffer.alloc(4);b.writeUInt32BE(i>>>0);return b}
function chunk(name,b){const data=Buffer.concat([Buffer.from(name),b]);return Buffer.concat([u32(b.length),data,u32(z.crc32(data))])}
function write(filename,rowsOfFrames,scale){
  const header=Buffer.concat([u32(rowsOfFrames[0].length*W*scale),u32(rowsOfFrames.length*H*scale),Buffer.from([8,6,0,0,0])]);
  const rows=[];
  for(const ids of rowsOfFrames)for(let y=0;y<H;y++){
    let row=[0];
    for(let i of ids)for(let x=0;x<W;x++){
      const c=frames[i][y][x];
      const rgb=c?parseInt(inks[c],16):0;
      for(let j=0;j<scale;j++) row.push(rgb>>16,(rgb>>8)&255,rgb&255,c?255:0)
    }
    for(let k=0;k<scale;k++) rows.push(Buffer.from(row))
  }
  fs.writeFileSync(filename,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',z.deflateSync(Buffer.concat(rows))),chunk('IEND',Buffer.alloc(0))]))
}
if(frames.length!==columns*(4+overlays.length))throw Error('Unexpected field actor frame count');
const sheet=Array.from({length:4+overlays.length},(_,r)=>Array.from({length:columns},(_,i)=>r*columns+i));
write(path.resolve(__dirname,'../pixel_top/field_actor.png'),sheet,1);
if(process.argv[2])write(process.argv[2],sheet.slice(0,4).map(row=>[0,1,2,13,14,9,10,22,23,12].map(i=>row[i])),4);

// The original standing cycle and its two strides share the same 40 x 52 cells.
const originalStanding=require('./field_standing.cjs')({origin,dot,rect,line,fill,star});
const start=frames.length;
for(const step of [0,1,-1])for(let v=0;v<3;v++)frame(()=>originalStanding(v,step));
write(path.resolve(__dirname,'../pixel_top/field_standing.png'),[frames.slice(start).map((_,i)=>start+i)],1);
