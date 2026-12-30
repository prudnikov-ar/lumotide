// Night Drift. Paint the distant horizon and eight 10 m storefronts for the web build.
import { chromium } from 'playwright'
import { mkdir, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'

function render(name) {
  const sky=name==='skyline'
  const [width,height]=sky?[1280,720]:[2048,1024]
  const cv=document.createElement('canvas')
  cv.width=width
  cv.height=height
  const g=cv.getContext('2d',{alpha:false,willReadFrequently:true})
  const tau=Math.PI*2
  let seed=807641
  function rand(a=0,b=1) {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0
    return a+(b-a)*seed/4294967296
  }
  function pick(list){return list[Math.floor(rand(0,list.length))]}
  function box(x,y,w,h,fill) {g.fillStyle=fill;g.fillRect(x,y,w,h)}
  function oval(x,y,rx,ry,c) {
    g.beginPath();g.ellipse(x,y,rx,ry,0,0,tau);g.fillStyle=c;g.fill()
  }
  function path(points,c,w=0) {
    g.beginPath()
    for(let i=0;i<points.length;i+=2)g.lineTo(points[i],points[i+1])
    if(w>0) {g.lineWidth=w;g.strokeStyle=c;g.stroke()}
    else {g.fillStyle=c;g.fill()}
  }
  function ramp(gradient,colors) {
    colors.forEach((v,i)=>gradient.addColorStop(i/(colors.length-1),v))
    return gradient
  }
  function vertical(y,h,...colors) {return ramp(g.createLinearGradient(0,y,0,y+h),colors)}
  function across(x,w,...colors) {return ramp(g.createLinearGradient(x,0,x+w,0),colors)}
  function glow(x,y,w,h,c,alpha=1) {
    g.save()
    g.globalCompositeOperation='screen'
    g.globalAlpha=alpha
    g.translate(x,y)
    g.scale(w,h)
    box(-1,-1,2,2,ramp(g.createRadialGradient(0,0,0,0,0,1),[c,c+'83',c+'35',c+'10',c+'00']))
    g.restore()
  }

  function skyline() {
    // Compressed dusk spectrum, framed by the dark upper sky.
    box(0,0,width,height,vertical(0,680,'#090d2d','#20194b','#513074','#ae4077','#fc6978','#fd8b79'))
    for(let i=0;i<420;i++){
      const x=rand(0,width),y=rand(0,372)
      oval(x,y,rand(.3,1.3),rand(.3,1.3),'rgba(250,220,255,'+rand(.08,.75)*(1-y/420)+')')
    }
    for(const [x,y] of [[523,146],[1010,202],[147,99],[733,252],[370,205]]) {
      glow(x,y,12,12,'#ffc4ff',.4)
      box(x-.5,y-3,1,6,'#ffe9fa83')
      box(x-2,y-.5,4,1,'#ffe9fa83')
    }
    const sx=640,sy=437,r=133
    glow(sx,sy,596,393,'#ff553c',.68)
    glow(sx,sy,331,274,'#ff843c',.74)
    glow(sx,sy,205,202,'#ff8b38',.84)
    g.save()
    g.beginPath();g.arc(sx,sy,r,0,tau);g.clip()
    const sun=vertical(sy-r,2*r,'#fff6b8','#ffce7e','#ff7844','#ff3455')
    box(sx-r,sy-r,r*2,101,sun)
    for(let i=0;i<10;i++){
      const y=sy-32+i*17
      box(sx-r,y,r*2,15-i*1.12,sun)
    }
    g.restore()

    // Wind-swept banks of cloud with slivers of light under them.
    for(let i=0;i<58;i++) {
      const x=i%2?rand(-150,388):rand(815,1278), y=rand(207,484)
      const w=rand(33,265),h=rand(.8,8)
      const shade=y<270?'#56358166':y<387?'#8b37636b':'#c034635a'
      path([x-w,y,x-w*.45,y-h*.41,x-w*.24,y-h,x+w*.14,y-h*.55,x+w*.29,y-h*.61,x+w,y,x+w*.31,y+h*.34,x-w*.36,y+h*.51],shade)
      box(x-w*.53,y+h*.33,w*.9,rand(.5,1.7),'#ffbc9680')
    }
    for(let i=0;i<42;i++) {
      const y=rand(240,470),x=rand(0,1260),w=rand(42,207)
      box(x,y,w,rand(.45,2.4),across(x,w,'#ffd3e100','#ffd3e14b','#ffd3e100'))
    }
    function tower(x,y,w,layer) {
      const base = ['#c4567d','#853f76','#492960','#241c48','#10152e'][layer]
      const shadow = ['#b64878','#75346d','#412258','#1b173d','#0d0e25'][layer]
      const dark=x<640?x:x+w*.69
      const lightEdge=x<640?x+w-1:x
      box(x,y,w,720-y,base)
      box(dark,y,w*.31,720-y,shadow)
      if(rand()>.24){
        const by=y-rand(6,w*.34)
        box(x+w*.16,by,w*.65,y-by,base)
        if(rand()>.4){
          const y1=by-rand(10,52),cx=x+w*.62
          box(cx,y1,1.6,by-y1,base)
          box(cx-2,y1+(by-y1)*.52,5,(by-y1)*.48,base)
          box(cx-1,y1-1,3,2,'#ff7388')
          if(layer>1)glow(cx,y1,13,9,'#ff2344',.66)
        }
      }
      box(lightEdge,y,1,190,'#fc5fa378')
      box(x,y,w,1.3,'#ff7ba978')
      const c=pick(['#ffa561','#ff77b7','#86ccff','#be92ff'])
      const h=layer<2?5:9,cols=Math.floor(w/(layer<2?5:8))
      for(let oy=6;oy<646-y;oy+=h) {
        const busy=rand()<.075
        for(let i=0;i<cols;i++){
          if(rand()>(busy?.71:.18))continue
          box(x+3+i*(w-4)/cols,y+oy,rand(1.7,4.2),rand(1.2,2.8),c+pick(['36','ad','69','99']))
        }
      }
      if(layer>1&&rand()>.42) {
        const l=rand(28,186),neon=pick(['#fa3081','#518dff','#3cd4ff','#bd5bfc'])
        box(lightEdge-3,y+3,2,l,neon)
        glow(lightEdge-3,y+l*.5,19,l*.9,neon,.54)
      }
    }
    function layer(n,widthMin,widthMax,base,slope,spread) {
      let x=-21
      while(x<1280){
        const w=Math.floor(rand(widthMin,widthMax))
        const dist=Math.min(1,Math.abs((x+w*.5-640)/640))
        const y=Math.round(base-dist*slope+rand(-spread,spread)*(.19+dist))
        tower(x,y,w,n)
        x+=w+Math.floor(rand(-5,9))
      }
    }
    layer(0,11,30,534,105,73)
    layer(1,21,49,561,202,79)
    layer(2,34,71,585,237,100)
    box(0,466,1280,188,vertical(466,188,'#f1439300','#ec41834f'))
    // An illuminated observation tower at the edge of the vanishing point.
    g.save()
    g.translate(470,589)
    const metal='#422657'
    for(const sign of [-1,1]) {
      path([sign*31,0,sign*10,-115,sign*9,-169],metal,5)
      path([sign*29,0,sign*9,-115,sign*8,-169],'#ff786c',1.8)
      for(let i=0;i<7;i++){
        const w=27-i*2.7
        path([sign*w,-16*i,-sign*(w-2.7),-16*(i+1)],metal,3)
        path([sign*w,-16*i,-sign*w,-16*i],'#ff8985',1)
      }
    }
    for(let y=-155;y<-116;y+=8)box(-8,y,16,6,'#ff9086')
    box(-27,-121,54,8,metal)
    box(-25,-119,50,1.8,'#ff809f')
    box(-22,-189,44,21,metal)
    box(-23,-168,46,3,'#ffc56c')
    box(-25,-182,50,3,'#ff7461')
    box(-24,-174,48,3,'#ff7461')
    box(-16,-198,32,8,metal)
    box(-8,-204,16,6,metal)
    box(-2,-239,4,35,metal)
    box(-1,-251,2,17,'#ffe09f')
    glow(0,-251,13,12,'#ff392c',.9)
    glow(0,-167,52,84,'#ff6a42',.66)
    g.restore()
    layer(3,43,86,636,264,119)
    layer(4,55,126,673,311,111)
    glow(623,555,347,163,'#ee3f95',.48)
    box(0,524,1280,196,vertical(524,196,'#130f2e00','#130f2e50','#130f2e'))
    box(0,0,1280,720,across(0,1280,'#00092165','#00092100','#00092100','#00092165'))
  }
  function blocks() {
    const cyan='#00ddff',pink='#ff2179',gold='#ff972c',purple='#9458ff',red='#ff3830',blue='#2578ff',mint='#27ffc3'
    const ink='#0b1021'
    function word(label,x,y,w,size,color) {
      g.font='900 '+size+'px "Noto Sans CJK JP","DejaVu Sans",sans-serif'
      g.textBaseline='middle'
      g.textAlign='center'
      g.fillStyle=color
      g.fillText(label,x,y,w)
    }
    function grille(x,y,w,h) {
      box(x,y,w,h,'#101728')
      box(x,y,w,1.5,'#505973')
      for(let j=3;j<h-1;j+=3)box(x+2,y+j,w-4,1,'#39485e')
    }
    function windowPane(x,y,w,h,tint) {
      const lit=rand()<.23
      const color=lit?pick(['#c7997f','#949bc7','#4989b4','#96859f']):pick(['#21415a','#241f41','#142a46'])
      box(x-1,y-2,w+2,h+6,'#090d1d')
      box(x+1,y+2,w-2,h-4,vertical(y,h,color,'#161530'))
      box(x,y,w,1.3,'#46546f')
      box(x+1,y+1,w-2,1.3,lit?'#ffe9cc87':tint+'29')
      box(x+1,y+h-4,w-2,3,'#11192e6e')
      if(rand()<.5) {
        const slats=rand(7,h-2)
        for(let i=3;i<slats;i+=2.6)box(x+2,y+i,w-4,1,'#13162983')
      } else {
        const div=w*rand(.12,.49)
        box(x+2,y+2,div,h-4,'#080e2148')
        box(x+w-div,y+2,div-2,h-4,'#080e2138')
      }
      box(x+w*.5-1,y+1,2,h-2,'#121831')
      if(w>50) {
        box(x+w*.25,y+1,1,h-2,'#141733')
        box(x+w*.75,y+1,1,h-2,'#141733')
        box(x,y+h*.23,w,1.4,'#11172d')
      }
    }
    function upperStory(i,y,c) {
      const facade=pick(['#23293f','#22263a','#232942','#23253a'])
      box(5,y+1,246,86,vertical(y,92,'#101326',facade,facade))
      box(5,y+4,246,1,'#424e6859')
      const count=[4,3,5,4,3,4,2,4][i]
      const pitch=216/count
      for(let j=0;j<count;j++){
        const left=20+j*pitch
        windowPane(left,y+16,pitch-8,i%2?48:57,c)
      }
      if([0,2,5,6].includes(i)) {
        // Balcony shadows, coping and rain streaks.
        box(10,y+65,237,17,'#171c33')
        box(8,y+65,240,2.4,'#465675')
        box(8,y+80,240,2.5,'#353953')
        box(8,y+83,240,5,'#0e1228')
        box(10,y+54,236,1.6,'#4e5473')
        for(let x=10;x<248;x+=8)box(x,y+55,1.6,10,'#394159')
        if(rand()<.52)grille(16,y+56,28,18)
      } else {
        box(8,y+72,239,1.3,'#475069')
        for(let x=25;x<232;x+=pitch) {
          if(rand()<.34)grille(x,y+69,24,14)
          box(x-2,y+74,1.6,10,'#0a142680')
        }
      }
    }
    function banner(x,y,h,label,c) {
      const w=34
      for(let j=10;j<h;j+=45)box(x-5,y+j,w+10,5,'#0b1120')
      box(x-3,y-3,w+6,h+9,'#060b1c')
      box(x,y,w,h,c)
      box(x+2,y+2,w-4,h-4,'#0c1026')
      const pitch=(h-14)/label.length
      for(let i=0;i<label.length;i++){
        const cy=y+7+pitch*(i+.5)
        word(label[i],x+w*.5,cy,w-5,Math.min(28,pitch),c)
        glow(x+w*.5,cy,31,32,c,.33)
      }
      glow(x+w*.5,y+h*.5,73,h*.8,c,.23)
    }
    function machine(x,y,c) {
      box(x+3,y+1,29,53,'#0b0e1e')
      box(x,y,29,53,'#2c3548')
      box(x,y,2,53,c)
      box(x+3,y+3,23,24,'#c7e4ff')
      for(let j=0;j<3;j++)for(let k=0;k<5;k++){
        box(x+5+k*4,y+4+j*8,3,6,pick([blue,pink,gold,'#154b53']))
      }
      box(x+3,y+30,22,17,'#181e33')
      box(x+17,y+32,7,3,'#70ffe1')
      box(x+5,y+41,13,4,'#070d21')
      glow(x+13,y+15,27,24,cyan,.32)
    }
    function storefront(i,label,tag,c,alt) {
      const glass=[1,3,4,6].includes(i)
      box(2,880,252,144,'#080e20')
      box(5,881,246,11,'#30365c')
      box(8,889,240,119,'#11152f')
      const light=glass?'#9cc9df':'#cc8060'
      for(let k=0;k<6;k++){
        const x=13+k*39
        box(x,936,35,78,vertical(936,78,light,'#271d38','#111728'))
        box(x+1,938,33,3,'#faf1bf')
        if((k===2||k===3)){
          box(x+1,943,33,2,'#11182f')
          box(x+1,992,33,3,alt+'74')
          box(x+(k===2?29:4),969,1.7,12,'#b2c5e0')
          box(x+1,997,33,14,'#0d132674')
        } else {
          if(glass){
            // Shelves and rows of small illuminated merchandise.
            for(let level=0;level<4;level++){
              const y=959+level*10
              box(x+2,y,31,2,light+'88')
              for(let j=0;j<8;j++)box(x+j*4+2,y-6,3,6,pick([alt,c,'#c98579','#948ebb'])+'80')
            }
            box(x,966,35,4,c)
            box(x,971,35,1.5,alt)
          } else {
            for(let j=0;j<10;j++)box(x+3*j+3,944,1.5,47,'#130d1d9e')
            box(x+1,989,33,26,'#1c1725')
          }
          box(x,1000,35,15,'#0c1023')
        }
        path([x,938,x+32,938,x+32,943,x+1,971],'#f6ffff18')
        box(x-1,936,1.1,77,c+'76')
      }
      box(11,1015,235,5,'#3b3e50')
      box(12,1016,232,1,'#46475a')
      // Illuminated fascia and eaves.
      box(4,888,248,49,ink)
      box(9,891,238,38,c)
      box(10,893,236,34,i===3?'#1a4755':'#101833')
      box(11,929,234,3,alt)
      box(11,933,234,2,'#d7fafd9e')
      if(i===1||i===6){
        box(15,895,226,30,alt+'8c')
        for(let j=0;j<4;j++)path([21+8*j,901,25+8*j,909,21+8*j,917],c,3)
        word(label,147,909,173,23,'#ffffff')
      } else {
        word(label,128,909,205,27,glass?'#c5ffff':c)
        for(const x of [22,234]) {
          oval(x,910,5,5,alt)
          glow(x,910,15,12,alt,.52)
        }
      }
      glow(128,912,174,63,c,.46)
      box(12,875,232,10,ink)
      box(14,875,228,1,'#364261')
      word(tag,128,879,210,8,'#bbbdea')
      if(!glass) {
        // Lanterns and short awning curtains.
        for(let k=0;k<7;k++){
          const x=77+k*15
          box(x,938,14,17,c+'8e')
          box(x+5,944,4,4,'#ffcabead')
        }
        for(const x of [29,225]){
          box(x-3,939,6,26,ink)
          oval(x,952,7,11,'#ed4e29')
          oval(x-2,952,3.8,9.3,'#ffb05a')
          for(let j=0;j<7;j++)box(x-6,945+2*j,12,.8,'#71282588')
          glow(x,952,25,30,'#ff6b15',.51)
        }
      } else machine(i===1?204:12,962,alt)
      // Darker, recessed pillars on every edge.
      for(const x of [2,247])box(x,936,7,87,across(x,7,ink,'#293350','#101429'))
      box(6,936,1.6,66,c)
      box(247,936,1.6,66,alt)
      glow(9,964,24,92,c,.5)
      glow(247,962,20,73,alt,.38)
    }

    const shop=[
      ['炭火焼肉','SUMIBI   •   GRILL','焼肉食堂',red,gold],
      ['NEON MART','24 H    /    OSAKA','コンビニ',cyan,blue],
      ['純喫茶  星','HOSHI    COFFEE','喫茶店',pink,cyan],
      ['GAME 88','ARCADE    •    OPEN ALL NIGHT','ゲーム',purple,pink],
      ['音  RECORDS','VINYL    &    MUSIC','レコード',blue,cyan],
      ['夜のラーメン','MIDNIGHT    RAMEN','ラーメン',gold,red],
      ['SHIFT 24','PARTS    •    SERVICE','カスタム',mint,blue],
      ['居酒屋  空','SORA    DINING','居酒屋',pink,gold]
    ]
    for(let i=0;i<8;i++){
      const [label,tag,verticalSign,c,alt]=shop[i]
      g.save()
      g.translate(i*256,0)
      g.beginPath();g.rect(0,0,256,1024);g.clip()
      box(0,0,256,1024,ink)
      for(let j=0;j<10;j++)upperStory(i,88*j-4,c)
      for(const x of [8,238]){
        box(x,0,7,884,across(x,7,'#0c1629','#44516c','#10152e'))
        for(let y=7;y<873;y+=49)box(x-1,y,9,3,'#18192a')
      }
      for(let j=0;j<69;j++) {
        const y=rand(0,910)
        box(rand(5,241),y,rand(.3,1.8),rand(8,89),'#00061028')
      }
      if(i%3!==0){
        const x=i%2===0?230:19
        box(x,300,1.6,573,alt)
        glow(x,642,30,500,alt,.24)
      }
      if(i===3||i===6){
        // Oversized neon shop logo, mounted on the upper floor.
        box(39,626,173,88,'#0d1329')
        box(42,628,167,2,c)
        box(42,709,167,2,c)
        for(let j=0;j<3;j++){
          const x=62+j*24
          path([x,647,x+17,669,x,691],alt,8)
        }
        word(i===3?'88':'24',163,666,61,50,c)
        glow(126,669,154,89,alt,.34)
      }
      box(0,0,256,768,vertical(0,768,'#0a0c1eaa','#0a0c1e00'))
      storefront(i,label,tag,c,alt)
      const h=verticalSign.length*36+17
      banner(i%2===0?11:210,865-h-rand(0,37),h,verticalSign,c)
      box(0,0,4,1024,'#080e1f')
      box(252,0,4,1024,'#080e1f')
      g.restore()
    }
  }
  if(sky) skyline()
  else blocks()
  const image=g.getImageData(0,0,width,height)
  for(let i=0;i<image.data.length;i+=4) {
    const grain=(rand()+rand()-1)*(sky?4:6)
    image.data[i]+=grain
    image.data[i+1]+=grain
    image.data[i+2]+=grain
  }
  g.putImageData(image,0,0)
  return cv.toDataURL('image/webp',.97).split(',')[1]
}

const browser=await chromium.launch({
  executablePath:process.env.CHROMIUM || (existsSync('/usr/bin/chromium')?'/usr/bin/chromium':undefined)
})
const folder=new URL('../drift/art/',import.meta.url)
try {
  const page=await browser.newPage()
  await mkdir(folder,{recursive:true})
  for(const name of ['skyline','blocks']) {
    const bytes=Buffer.from(await page.evaluate(render,name),'base64')
    await writeFile(new URL(name+'.webp',folder),bytes)
  }
} finally {
  await browser.close()
}
