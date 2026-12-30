// Portrait seascape. Generate the static layers with node Tools/reef.mjs.
type Brush = CanvasRenderingContext2D
const TAU = Math.PI * 2

export function paint(g: Brush) {
  const sky='#087f9d', mid='#08436a', deep='#0d2250', sand='#25154d', foam='#5affed'
  let seed = 237
  function rand(a=0, b=1) {
    seed = Math.imul(1664525, seed) + 1013904223 >>> 0
    return a + (b-a)*seed/4294967296
  }
  function ramp(grad: CanvasGradient, ...colors: string[]) {
    colors.forEach((v,i)=>grad.addColorStop(i/(colors.length-1),v))
    return grad
  }
  function path(d: string, fill: CanvasGradient|string) {
    g.fillStyle=fill
    g.fill(new Path2D(d))
  }
  function dot(x: number,y: number,r: number,color: string) {
    g.fillStyle=color
    g.beginPath()
    g.arc(x,y,r,0,TAU)
    g.fill()
  }
  function light(x: number,y: number,r: number,color: string) {
    g.fillStyle=ramp(g.createRadialGradient(x,y,0,x,y,r),color,color.slice(0,7)+'00')
    g.fillRect(x-r,y-r,2*r,2*r)
  }

  g.fillStyle=ramp(g.createLinearGradient(0,-35,0,770),sky,mid,deep,sand)
  g.fillRect(0,0,400,760)
  light(202,535,222,'#3873ff26')
  light(176,-49,269,foam+'6e')
  light(157,-18,96,'#afffcc78')
  g.save()
  g.globalCompositeOperation='screen'
  for (let i=0;i<17;i++) {
    // All rays fan out from a high vanishing point.
    const x=rand(-15,405), bottom=rand(185,510), end=x+(x-195)*bottom/350-48, w=rand(3,43)
    g.fillStyle=ramp(g.createLinearGradient(0,0,0,bottom),foam+(i%3?'17':'29'),foam+'00')
    g.beginPath()
    g.moveTo(x,0); g.lineTo(end,bottom); g.lineTo(end+w*2.15,bottom); g.lineTo(x+w,0)
    g.fill()
  }
  for (let i=0;i<145;i++) {
    const x=rand(-20,410), y=rand(0,1)**2*78, w=rand(5,68)
    g.globalAlpha=(1-y/80)*rand(.04,.31)
    g.save()
    g.translate(x,y)
    g.scale(w/25,rand(.4,1.6))
    path('M-25 0Q-16 -2 -1 -1T25 -2 Q14 1 4 2Q-8 -1 -25 0',foam)
    g.restore()
  }
  g.restore()
  // Thin light scattering near the surface.
  light(183,22,100,'#affaff13')
  light(215,39,65,'#92ffff1f')
  // The farther rock bridges dissolve into the blue water.
  g.save()
  const far=ramp(g.createLinearGradient(0,228,0,648),'#07245109','#09193c4d','#140d3600')
  path('M0 192L37 233 47 261 54 255 62 276 64 299 84 320 92 324 110 353Q130 371 150 367L169 361 177 367 170 376Q150 383 144 395Q124 407 125 460L111 539 139 702H92Q100 475 91 431Q89 400 69 406Q45 411 51 469L79 693H0Z',far)
  path('M405 157L374 205 368 239 349 247 334 266 334 279 325 297 301 308 292 329 274 338 260 327 252 337 267 368 271 401 263 407 267 452 253 567 283 594 311 407Q319 322 350 360L355 414 355 666H405Z',far)
  const arch=ramp(g.createLinearGradient(0,345,0,687),'#04143640','#06123886','#090d3000')
  path('M0 318L14 341 17 371 32 399 31 416 40 430 44 456 63 493 71 498 97 513 110 525 143 533 163 529 182 542 164 554 150 585 147 604 134 730H109L118 604Q120 576 100 565Q72 557 69 597L79 720H0Z',arch)
  path('M408 295L387 319 381 342 353 392 347 424 330 440 303 447 289 444 273 452 281 461 291 495 304 518 316 570 274 689H400Z',arch)
  g.restore()
  g.fillStyle=ramp(g.createLinearGradient(0,0,400,0),'#01072f69','#07073000','#01032679')
  g.fillRect(0,0,400,760)
  light(189,725,156,'#8749d942')
  path('M0 558L57 593 80 625 109 642 158 677 186 683 240 665 263 658 280 639 306 628 330 592 383 541 400 531V760H0Z','#140e3d6e')


  // Branching sea fans. Smaller branches curve out toward the light.
  function fan(x: number,y: number,h: number,a: number,level: number,col: string,tip: string) {
    g.save()
    g.translate(x,y)
    g.rotate(a)
    const w=level*.48+.35
    const bend=rand(-.45,.45)*h
    g.lineWidth=w
    g.strokeStyle=col
    g.beginPath()
    g.moveTo(0,0)
    g.bezierCurveTo(0,-h*.5,bend,-h*.5,bend,-h)
    g.stroke()
    if(level>0) {
      fan(bend,-h,h*rand(.63,.91),rand(-.4,.4),level-1,col,tip)
      const dir=rand()>.5?-1:1
      fan(bend*.5,-h*.52,h*rand(.55,.95),dir*rand(.45,1.1),level-1,col,tip)
      if(level>2)fan(bend*.85,-h*.8,h*.7,-dir*.65,level-2,col,tip)
    } else {
      dot(bend,-h,rand(.37,1.1),tip)
    }
    g.restore()
  }

  function kelp(x:number,y:number,height:number,angle:number,hue:number,lum:number) {
    g.save()
    g.translate(x,y)
    g.rotate(angle)
    const wid=height*rand(.06,.17), bend=height*rand(-.18,.18)
    const color=(l:number)=>'hsl('+hue+',72%,'+(l*lum)+'%)'
    const leaf=ramp(g.createLinearGradient(0,0,0,-height),color(6),color(18),color(43))
    g.fillStyle=leaf
    g.beginPath()
    g.moveTo(0,0)
    g.bezierCurveTo(-wid,-height*.35,bend-wid*1.65,-height*.75,0,-height)
    g.bezierCurveTo(bend,-height*.62,wid*1.75,-height*.57,0,0)
    g.fill()
    g.fillStyle='#06143245'
    g.beginPath()
    g.moveTo(0,0)
    g.bezierCurveTo(0,-height*.56,bend-wid*.4,-height*.64,0,-height)
    g.bezierCurveTo(bend,-height*.62,wid*1.75,-height*.57,0,0)
    g.fill()
    g.restore()
  }
  function bouquet(x:number,y:number,h:number,hue:number,lum:number) {
    for(let i=0;i<9;i++)kelp(x,y,h*rand(.48,1),i*.25-.9,hue+rand(-9,9),lum*rand(.59,1))
  }

  function tubes(x:number,y:number,h:number,hue:number) {
    g.save()
    g.translate(x,y)
    const c=(l:number)=>'hsl('+hue+',77%,'+l+'%)'
    for(let i=0;i<6;i++) {
      const height=h*rand(.59,1),rad=height*rand(.075,.21)
      g.save()
      g.rotate(rand(-.68,.7))
      g.fillStyle=ramp(g.createLinearGradient(0,0,0,-height),c(8),c(28),c(54))
      g.beginPath()
      g.moveTo(-2,0)
      g.lineTo(-rad,-height)
      g.lineTo(rad,-height)
      g.lineTo(3,0)
      g.fill()
      g.fillStyle=c(16)
      g.beginPath();g.ellipse(0,-height,rad,rad*.48,0,0,TAU)
      g.fill()
      g.strokeStyle=c(70)
      g.lineWidth=1.6
      g.stroke()
      g.restore()
    }
    g.restore()
  }
  function tendril(x:number,y:number,h:number,hue:number) {
    g.save()
    g.translate(x,y)
    g.strokeStyle='hsl('+hue+',65%,18%)'
    g.lineWidth=1.7
    g.beginPath()
    for(let i=0;i<25;i++){
      const r=i/24
      const dx=9*Math.sin(r*9),dy=-r*h
      g.lineTo(dx,dy)
    }
    g.stroke()
    for(let i=0;i<19;i++){
      const r=i/18
      const dx=9*Math.sin(r*9),dy=-r*h
      const sign=i%2?1:-1
      kelp(dx,dy,rand(.69,1.1)*(36-24*r),sign*rand(.55,1.1)+Math.sin(9*r)*.21,hue,rand(.5,.74))
      dot(dx,dy,rand(.7,1.6),'#2dc1d97e')
    }
    g.restore()
  }

  g.lineCap='round'
  // Traces of distant coral forests on the ridges.
  g.save()
  const plantSeed=seed
  g.globalAlpha=.088
  bouquet(161,543,28,192,.39)
  bouquet(147,537,21,199,.39)
  bouquet(123,536,19,224,.39)
  bouquet(305,454,33,203,.35)
  bouquet(320,447,17,210,.31)
  bouquet(170,680,38,235,.69)
  bouquet(218,677,49,256,.52)
  bouquet(254,668,31,260,.48)
  bouquet(32,423,26,198,.34)
  bouquet(379,357,47,190,.48)
  g.restore()
  for(let i=0;i<94;i++){
    const [x,y]=[[147,531],[291,447],[367,377],[220,655],[103,624],[62,511],[4,347]][i%7]
    dot(x+rand(-23,26),y+rand(-21,19),rand(.35,.88),'#708be83c')
  }
  seed=plantSeed

  light(355,622,76,'#c744ff30')
  light(25,615,78,'#5d56ff34')
  for(const mirror of [false,true]) {
    g.save()
    if(mirror){g.translate(400,8);g.scale(-1,1)}
    // Secondary silhouette behind the nearest reef.
    g.save()
    g.globalAlpha=.46
    g.scale(.64,1)
    bouquet(-13,521+(mirror?17:-39),mirror?109:89,209,.6)
    g.restore()
    bouquet(35,667,97,195,.55)
    fan(18,640,29,.18,4,'#28205d','#6553bf')
    bouquet(98,708,58,224,.78)
    bouquet(176,728,38,195,.51)
    path('M0 439L9 473 11 531 27 570 22 610 38 657 63 667 95 690 156 699 196 722 225 760H0Z','#0a1036')
    if(mirror) {
      tendril(13,614,141,219)
      bouquet(3,618,128,186,.81)
      fan(7,662,32,.25,5,'#843b8d','#fa83b2')
      bouquet(52,723,68,185,1)
      tubes(123,732,45,272)
    } else {
      tendril(6,634,121,195)
      bouquet(0,602,85,269,.86)
      fan(29,704,31,.49,5,'#9b386e','#ff789a')
      tubes(2,663,50,266)
      bouquet(100,731,66,182,.78)
    }
    path('M-1 478L5 510 3 539 9 573 8 600 18 620 16 647 23 664 53 676 63 692 92 704 129 714 169 717 206 733 220 760H-1Z','#060927')
    bouquet(10,692,63,193,.87)
    bouquet(58,736,65,235,.96)
    fan(143,749,20,.38,4,mirror?'#592b89':'#992f74','#eb79c3')
    bouquet(157,752,42,203,.95)
    bouquet(200,774,45,254,.78)
    tubes(14,737,mirror?46:52,mirror?303:280)
    for(let i=0;i<34;i++) {
      const x=rand(0,198), y=733-Math.pow((200-x)/200,2)*78+rand(-24,17)
      const tip=i%3?'#49edff':'#ff73e3'
      const r=rand(.4,1.67)
      light(x,y,r*6,tip+'52')
      dot(x,y,r,tip+'d8')
      dot(x,y,r*.54,'#ffffffaa')
    }
    for(let x=0;x<205;x+=rand(16,45))bouquet(x,790-rand(0,32),rand(40,83),rand(195,241),.38)
    g.restore()
  }

  light(24,651,51,'#f530912c')
  light(352,697,71,'#6225ff42')
  light(102,723,49,'#278bff38')
}
