// Original outfit and face from 0.01fix. Keep this layer independent of the shared pose sheet.
module.exports = function originalStanding({origin, dot, rect, line, fill, star}) {
  function eye(x,y){
    rect('edge',x,y,3,4);
    rect('blue',x,y+1,2,3);
    rect('ice',x,y+3,2,1);
    dot('white',x,y+1);
    line('hairline',x-1,y-2,x+1,y-2)
  }
  function head(view,x,y){
    origin(x,y);
    fill('shade',-10,13,-10,7,-8,4,-5,2,4,2,8,4,10,8,10,13,8,17,5,19,-6,19);
    fill('lilac',-10,11,-9,6,-5,2,-3,1,3,1,8,4,10,9,7,14,1,15,-7,14);
    fill('light',-8,7,-6,4,-2,2,2,2,6,4,7,6,1,4,-1,4,-5,5);
    line('shade',-1,3,1,4,3,7);
    line('light',0,4,-2,6,-3,9);
    line('shine',-7,6,-6,5,-6,7,-4,6);dot('shine',-3,6);
    line('shine',5,6,6,7,7,7);
    if(view===2){
      fill('dark',-10,12,-6,16,-2,17,7,14,10,11,8,18,3,21,-6,20);
      fill('shade',-9,11,-7,13,0,15,7,12,9,10,7,16,2,18,-6,16);
      line('lilac',-8,10,-6,14,-5,14);line('lilac',0,9,0,13,1,15);
      line('light',4,7,6,10,6,13);line('hairline',-7,19,-4,17,-3,15);
      star(x+9,y+10);return
    }
    const side=view===1;
    fill('blush',side?0:-7,10,8,9,side?10:7,15,side?7:3,19,side?3:-3,19,side?-1:-7,15);
    if(side){
      fill('skin',0,13,3,9,8,11,10,15,7,18,3,18,0,16);
      eye(5,12);dot('edge',4,12);line('blush',4,16,6,16);dot('ear',8,17);
      fill('dark',-7,12,-4,11,0,8,2,12,1,17,-2,21,-1,16,-5,17);
      fill('lilac',-7,11,-4,9,0,7,1,13,-1,17,0,13,-4,16);
      line('light',-3,10,-3,12,-5,15);line('shade',5,8,9,12,10,12);
      fill('lilac',2,6,6,7,9,11,6,10,4,9,3,13);
      dot('shine',5,8);star(x-4,y+11)
    }else{
      fill('skin',-6,11,5,10,7,14,5,17,2,19,-2,19,-6,16);
      eye(-5,12);eye(3,12);dot('edge',-6,12);dot('edge',6,12);
      line('blush',-6,16,-4,16);line('blush',4,16,6,16);dot('ear',0,17);
      fill('shade',-7,9,1,7,4,9,1,14,0,12,-1,11,-4,10,-7,13);
      fill('lilac',-6,8,0,6,4,8,1,13,1,9,-2,11,-2,9,-5,10);
      line('light',1,8,1,10);line('light',4,8,6,10);
      for(let s of [-1,1]){
        origin(x,y,s);line('dark',7,11,7,16,9,19);line('light',8,11,8,15,9,17)
      }
      star(x-8,y+10)
    }
  }
  function hair(view,y,step){
    origin(0,y);
    if(view===1){
      // Let the fringe end at the cheek. The long hair falls behind the sleeve.
      const tail=-11-(step!==0?1:0);
      fill('dark',-10,11,-2,13,-3,20,-5,24,-6,29,-7,31,-8,29,tail+1,31,tail,29,-10,20);
      fill('shade',-10,12,-6,15,-7,22,tail+3,28,tail+1,29,tail+1,23);
      line('lilac',-10,15,-10,21,tail+1,25);
      line('shade',-5,19,-6,23,-7,27);
      line('hairline',-4,20,-5,23,-6,28);
      return
    }
    // Narrow the tips very slightly. The upper locks stay still during a stride.
    for(const s of [-1,1]){
      origin(0,y,s);
      const tip=10+s*step;
      fill('dark',6,11,10,11,10,22,tip,28,tip-1,31,tip-2,29,tip-4,30,5,19);
      fill('shade',8,13,10,13,10,22,tip-1,28,tip-2,25,7,23);
      line('lilac',9,14,9,21,tip-1,24);
      line('hairline',7,18,7,22,tip-3,28);
    }
    if(view===2){
      origin(0,y);
      fill('dark',-8,10,8,10,7+step,29,4+step,31,2+step,30,step,32,-3+step,30,-5+step,31,-7+step,28);
      fill('shade',-8,14,7,14,5+step,27,3+step,29,2+step,25,-1+step,30,-3+step,27,-5+step,29,-7,24);
      line('lilac',-6,17,-6,22,-5+step,26);
      line('dark',-3,20,-3,23,-2+step,27);
      line('lilac',1,19,1,24,step,26);
      line('light',5,16,5,20);line('lilac',5,21,4+step,25);
    }
  }
  function jacket(x,y,h,side){
    origin(x,y);
    fill('boot',-6,1,4,0,6,3,4,h-4,7,h,-7,h,-4,h-4);
    fill('coat',-5,1,3,1,4,4,3,h-4,-4,h-4);
    fill('trim',-5,1,4,0,1,5);fill('white',-3,1,3,1,1,4);
    rect('boot',-4,h-4,9,2);rect('gold',0,h-4,2,2);
    line('silk',-6,h,-1,h-1,0,h,6,h);dot('trim',3,h-1);dot('light',-4,h-1);
    if(!side){
      fill('gold',0,5,-3,6,-3,4,3,4,3,6);rect('gem',0,5,1,2);dot('white',0,4)
    }
  }
  function sleeve(x,y,s,reach){
    origin(x,y,s);
    fill('edge',-2,0,1,0,2,3,reach+1,7,reach-2,7,-2,4);
    line('cuff',0,1,0,3,reach,6);
    line('trim',-1,1,1,1);
    rect('gold',reach-1,5,2,1);rect('skin',reach-1,6,2,2)
  }
  function boot(x,y,s,len,step){
    origin(x,y,s);
    fill('edge',-2,0,1,0,1+step,len-2,2+step,len-1,2+step,len,-2+step,len);
    line('cuff',-1,1,step-1,len-2);rect('gold',step-1,len-4,2,1);
    rect('boot',step-1,len-1,3,1);dot('trim',step+1,len-1)
  }
  function stand(view,step){
    const side=view===1;
    const y=step?7:8;
    if(view!==2)hair(view,y,step);
    if(side){
      boot(2,y+23,1,11,-4*step);boot(-1,y+23,1,12,4*step)
    }else{
      for(let s of [-1,1])boot(3*s,y+23,s,11+s*step,step?1:0)
    }
    jacket(0,y+16,10,side);
    if(!side)sleeve(6,y+17,1,1);
    sleeve(side?-2:-6,y+17,-1,side?step*3:1);
    if(view===2)hair(view,y,step);
    head(view,0,y)
  }
  return stand;
};
