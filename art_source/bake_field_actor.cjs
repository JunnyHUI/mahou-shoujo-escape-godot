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
// The original standing cycle and its two strides share the same 40 x 52 cells.
const originalStanding=require('./field_standing.cjs')({origin,dot,rect,line,fill,star});
for(const step of [0,1,-1])for(let v=0;v<3;v++)frame(()=>originalStanding(v,step));
write(path.resolve(__dirname,'../pixel_top/field_standing.png'),[frames.map((_,i)=>i)],1);
