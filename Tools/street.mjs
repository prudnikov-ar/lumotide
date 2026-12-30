// Offline art generator for the infinite road. Measurements are in world pixels.
import { chromium } from 'playwright'
import { mkdir, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'

function render(name) {
  const road = name === 'asphalt'
  const [width, height, scale] = road ? [300,800,3] : [168,1200,2]
  const canvas = document.createElement('canvas')
  canvas.width = width * scale
  canvas.height = height * scale
  const g = canvas.getContext('2d',{alpha:false,willReadFrequently:true})
  g.scale(scale,scale)
  let seed = 53962
  const tau = 2*Math.PI
  function random(a=0,b=1) {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0
    return a+(b-a)*seed/4294967296
  }
  function shade(x,y,dx,dy,...colors) {
    const grad=g.createLinearGradient(x,y,x+dx,y+dy)
    colors.forEach((c,i)=>grad.addColorStop(i/(colors.length-1),c))
    return grad
  }
  function box(x,y,w,h,color) {g.fillStyle=color; g.fillRect(x,y,w,h)}
  function oval(x,y,rx,ry,c) {
    g.beginPath()
    g.ellipse(x,y,rx,ry,0,0,tau)
    g.fillStyle=c
    g.fill()
  }
  function line(points,w,c) {
    g.strokeStyle=c
    g.lineWidth=w
    g.beginPath()
    for(let i=0;i<points.length;i+=2)g.lineTo(points[i],points[i+1])
    g.stroke()
  }
  function glow(x,y,w,h,c,alpha=1) {
    g.save()
    g.translate(x,y)
    g.scale(w,h)
    g.globalCompositeOperation='screen'
    g.globalAlpha=alpha
    const light=g.createRadialGradient(0,0,0,0,0,1)
    light.addColorStop(0,c)
    light.addColorStop(.47,c+'69')
    light.addColorStop(1,c+'00')
    box(-1,-1,2,2,light)
    g.restore()
  }

  // Smooth periodic noise, with an integer number of cells per tile.
  function field(nx,ny) {
    const cells = Float32Array.from({length:nx*ny},()=>random(-1,1))
    return (u,v)=>{
      const x=u*nx,y=v*ny,i=x|0,j=y|0,f=x-i,t=y-j
      const a=i%nx,b=(i+1)%nx,c=(j%ny)*nx,d=((j+1)%ny)*nx
      const xi=f*f*(3-2*f), yi=t*t*(3-2*t)
      return (cells[c+a]*(1-xi)+cells[c+b]*xi)*(1-yi)
          +(cells[d+a]*(1-xi)+cells[d+b]*xi)*yi
    }
  }

  function asphalt() {
    const image=g.createImageData(canvas.width,canvas.height)
    const fine=field(230,520),stone=field(73,154),blur=field(9,8),grime=field(27,31),wear=field(112,5)
    let idx=0
    for(let y=0;y<canvas.height;y++) {
      const v=y/canvas.height
      for(let x=0;x<canvas.width;x++) {
        const u=x/canvas.width
        const gutter=Math.abs(u-.5)*2
        const rain=blur(u,v)
        const wet=grime(u,v)
        const base=2.9*fine(u,v)+1.8*stone(u,v)+2.8*rain+2.6*wet+1.5*wear(u,v)
        const roll=2.3*Math.cos((u+.04*rain)*tau*5)-2*gutter**2
        const tone=base+roll-12*gutter**17
        const haze=6*gutter**9
        image.data[idx++]=35+tone+haze*(u<.5?.15:1)
        image.data[idx++]=42+tone+haze*(u<.5?.92:.18)
        image.data[idx++]=57+tone+haze*1.12
        image.data[idx++]=255
      }
    }
    g.putImageData(image,0,0)

    // Differently aged repair patches and hairline fractures.
    for(const [x,y,w,h] of [[37,478,42,103],[216,118,57,38],[81,509,22,72],[215,566,74,114]]) {
      box(x,y,w,h,'#03081b22')
      box(x+1.2,y+1.2,w-2.4,h-2.4,'#7385ac12')
      box(x,y,w,.48,'#68708142')
      box(x+w,y,1,h,'#00051222')
    }
    function crack(x,y,angle,n,strength) {
      const p=[x,y]
      for(let i=0;i<n;i++){
        angle+=random(-.63,.63)
        const step=random(2,7)
        x+=Math.cos(angle)*step
        y+=Math.sin(angle)*step
        p.push(x,y)
        if(n>8&&random()<.17)crack(x,y,angle+random(-1.4,1.4),6,strength*.5)
      }
      g.save()
      g.translate(.6,.7)
      line(p,strength,'#a5acc422')
      g.translate(-.6,-.7)
      line(p,strength*2.7,'#040a1515')
      line(p,strength,'#030a1590')
      g.restore()
    }
    crack(-4,137,-.5,23,.82)
    crack(302,387,3.8,24,.7)
    crack(288,674,2.1,14,.62)
    crack(37,523,2.8,10,.5)

    // Feathered rubber arcs left by earlier racers.
    function skid(x0,y0,sign,duration) {
      g.save()
      g.translate(x0,y0)
      g.scale(sign,1)
      for (const dx of [0,27]) {
        const fade=shade(0,0,0,duration,'#04091700','#02071336','#01051448','#0408141b','#04091700')
        for(const offset of [-2,-.6,.6,2]) {
          g.beginPath()
          g.moveTo(dx+offset,0)
          g.bezierCurveTo(dx+offset-12,duration*.38,dx+offset+99,duration*.48,dx+offset+83,duration)
          g.strokeStyle=fade
          g.lineWidth=1.18
          g.stroke()
        }
      }
      g.restore()
    }
    skid(172,159,-1,381)
    skid(195,184,-1,374)
    skid(71,531,1,238)
    // Inspection cover with recessed cast-iron lattice.
    g.save()
    g.translate(246,634)
    g.rotate(.25)
    for (const [radius,color] of [[11.7,'#111825'],[11,'#3b4454'],[10.5,'#121826'],[9,'#292f3e'],[8.3,'#151e2f']]) {
      oval(0,0,radius,radius,color)
    }
    for(let y=-7.5;y<=7.5;y+=1.75) {
      const end=Math.sqrt(62-y*y)
      box(-end,y,2*end,.81,'#303a4d')
      box(y,-end,.55,2*end,'#2d3747')
    }
    oval(0,0,3.4,3.4,'#30394a')
    oval(0,0,2.8,2.8,'#202735')
    for(let i=0;i<8;i++){g.rotate(tau/8);oval(0,9.7,.45,.45,'#4e5867')}
    g.restore()
    for(const y of [65,331,579])for(const x of [1,291]) {
      box(x,y,8,19,'#485162')
      box(x+.4,y+.4,7.5,18.3,'#121825')
      for(let yy=2;yy<18;yy+=2.2)box(x+.8,y+yy,6.4,.74,'#343c50')
      box(x+3.9,y,.6,18,'#454e5c')
    }
  }

  function street() {
    const cyan='#08ecff', blue='#5f77ff', rose='#ff248d', gold='#ffa72d'
    box(0,0,width,height,'#0e1224')
    // Granite pavers, fluted tactile guidance and curb joints.
    // Split a matching paver across the loop boundary.
    const firstSeed=seed
    for(let i=0;i<=80;i++) {
      const afterPavers=seed
      if(i===80)seed=firstSeed
      const y=i*15-7.5
      box(0,y,5,14.4,shade(0,0,5,0,'#2b3349','#69738e','#515d71','#31384c'))
      box(.68,y,1,14.4,'#94b2c578')
      box(2,y+4,2,7,i%4===0?'#dca95e':'#707e99')
      for(let j=0;j<4;j++) {
        const x=5.5+j*8
        box(x,y,7.6,14.65,['#313952','#262e47','#2a334b','#313954'][Math.floor(random(0,4))])
        box(x,y,.5,14.65,'#90a6c12a')
        box(x,y,7.6,.6,'#aebbde24')
      }
      box(24,y,5.4,14.5,'#625045')
      for(let j=0;j<3;j++)box(24.55+j*1.6,y+.5,.8,13.2,'#ac875b99')
      if(i===80)seed=afterPavers
    }
    for(let i=0;i<180;i++)box(random(4,37),random(8,1185),random(.5,2),random(.85,3.8),'#060c2655')

    function blower(x,y,r) {
      box(x-r-1,y-r-1,2*r+5,2*r+5,'#05091a94')
      box(x-r,y-r,2*r,2*r,shade(x-r,y-r,2*r,2*r,'#424d64','#26344f'))
      box(x-r,y-r,1,2*r,'#61748b')
      box(x-r,y-r,2*r,1,'#6d799a')
      oval(x,y,r*.84,r*.84,'#14223b')
      g.save();g.translate(x,y)
      for(let i=0;i<9;i++){
        g.rotate(tau/9)
        line([0,0,2,r*.66],r*.23,'#212d48')
        line([0,1,.3,r*.75],.6,'#506384')
      }
      oval(0,0,r*.27,r*.27,'#445672')
      g.restore()
    }

    function waterTower(x,y,r) {
      // Raised steel tank and narrow access ladder.
      oval(x+7,y+6,r+1,r+1,'#080e2096')
      oval(x,y,r,r,'#0b172b')
      oval(x,y,r-1,r-1,shade(x-r,y-r,r*2,r*2,'#61667d','#313750','#0f152f'))
      oval(x,y,r-3,r-3,'#222940')
      oval(x,y,r-4,r-4,shade(x,y-r,0,r*2,'#444a61','#1a2138'))
      oval(x+2,y,4,4,'#1b243d')
      oval(x+1.5,y-1,3,3,'#4e5368')
      box(x-3,y+r,7,9,'#171c34')
      box(x-3,y+r,1,9,'#727089')
      box(x+3,y+r,1,9,'#727089')
      for(let j=0;j<3;j++)box(x-3,y+r+j*3,7,.65,'#727089')
    }

    function building(x,y,h,color,secondary,style) {
      box(x-6,y-2,168-x+6,h+7,'#0406179d')
      // Reflective shop front.
      const awning=x-6
      box(awning,y,11,h,'#101735')
      for(let dy=8;dy<h-14;dy+=16) {
        box(awning,y+dy,8,14,'#27324e')
        box(awning+1,y+dy,4,13,color+(random()>.3?'73':'28'))
        box(awning+1,y+dy,4,.9,secondary+'a8')
        box(awning+1,y+dy+9,4,2,'#ecffff40')
        box(awning+5,y+dy,1,14,'#060c26')
      }
      box(awning-3,y+6,3,h-14,color+'aa')
      box(awning-2,y+6,.86,h-14,'#ffffffaa')
      for(const ty of [-height,0,height]) {
        glow(awning-1,y+ty+h*.5,32,h*.8,color,.27)
      }
      // Parapet surrounds a tiled roof deck.
      box(x,y,170-x,h,'#0f152f')
      box(x+1.5,y+2,170-x,h-4,shade(x,y,95,0,'#303952','#202a42','#171f35'))
      box(x+4,y+5,170-x,h-10,'#161f37')
      for(let dy=7;dy<h-10;dy+=14) {
        for(let xx=x+5;xx<167;xx+=14) {
          box(xx,y+dy,13.65,Math.min(h-dy-5,13.65),random()>.5?'#20283e':'#1e263e')
        }
      }
      box(x,y,1.3,h,color+'96')
      box(x,y,168-x,1.7,'#66749b94')
      const row=y+h-37
      line([x+79,row,x+79,y+16,164,y+16],6,'#0f162c')
      line([x+78,row,x+78,y+15,164,y+15],3.2,'#34425a')
      line([x+77,row,x+77,y+14,164,y+14],.7,'#516586')
      if(style===0) {
        for(let i=0;i<3;i++)blower(x+21,y+25+i*24,9)
        waterTower(x+58,y+56,17)
      } else if(style===1) {
        // Skylight grids and a red aircraft warning light.
        box(x+12,y+13,45,79,'#101937')
        for(let row=0;row<5;row++)for(let col=0;col<2;col++) {
          const xx=x+14+col*21, yy=y+15+row*15
          box(xx,yy,19,13,shade(xx,yy,15,12,'#586987','#2b3852','#1b2948'))
          box(xx,yy,19,.7,color+'5e')
          box(xx+7,yy+1,.6,11,'#172241')
        }
        glow(x+13,y+15,12,12,'#ff3159',.61)
        oval(x+13,y+15,1.3,1.3,'#ff839c')
      } else {
        for(let i=0;i<2;i++)blower(x+56,y+28+i*26,11)
        waterTower(x+24,y+31,15)
        waterTower(x+24,y+76,14)
      }
      box(x+9,row-2,63,29,'#0d132a')
      box(x+10,row,59,25,'#25314b')
      box(x+10,row,2,25,'#3b4e6d')
      for(let i=0;i<14;i++)box(x+14+i*3.8,row+3,1.5,19,'#101b33')
      // Corrugated shade canopies.
      for(let j=0;j<3;j++) {
        box(x-4,y+h-45+j*12,18,11,'#172337')
        box(x-4,y+h-45+j*12,1,9,secondary)
        for(let k=0;k<6;k++)box(x-1+k*2,y+h-45+j*12,.9,11,'#47516d')
      }
    }

    function blade(x,y,c,shape) {
      // Symbols stay legible when this strip is mirrored and offset.
      box(x+4,y-22,38-x,4,'#141a32')
      box(x+4,y+18,38-x,4,'#141a32')
      box(x-1,y-26,15,54,'#01051ecc')
      box(x,y-26,13,51,c)
      box(x+1.2,y-25,10.6,49,'#121831')
      for(let i=-1;i<2;i++) {
        const yy=y-1+i*14
        if(shape===0) {
          line([x+3,yy+3,x+6.5,yy-3,x+10,yy+3],2,c)
          line([x+3,yy+3,x+6.5,yy-3,x+10,yy+3],.65,'#ffffff')
        } else if(shape===1) {
          oval(x+6.5,yy,4.2,4.2,c)
          oval(x+6.5,yy,2.4,2.4,'#101830')
        } else {
          line([x+2.6,yy,x+10.4,yy],2,c)
          line([x+6.5,yy-4,x+6.5,yy+4],2,c)
        }
      }
      glow(x+5,y,32,55,c,.38)
      glow(x+6,y,10,40,c,.24)
    }
    building(42,25,196,cyan,rose,0)
    building(54,235,151,blue,cyan,1)
    building(46,428,199,rose,gold,2)
    building(55,641,174,cyan,blue,1)
    building(41,863,135,gold,rose,0)
    building(48,1007,167,rose,cyan,2)
    blade(21,93,cyan,0)
    blade(29,286,rose,1)
    blade(23,492,rose,2)
    blade(29,766,cyan,1)
    blade(22,925,gold,0)
    blade(27,1106,rose,0)
    // Service alley drains, delivery hatch and stacks of pallets.
    for(const y of [406,840,1189]) {
      box(32,y-8,43,14,'#181e36')
      for(let i=0;i<18;i++)box(35+i*2,y-6,1,10,'#0f1226')
      box(82,y-9,24,16,'#3a3551')
      for(let i=0;i<5;i++)box(83+i*4.5,y-8,2,14,'#161c30')
      box(5,y-7,29,14,'#26324a')
      for(let i=0;i<6;i++)box(5+i*5,y-7,2,14,'#45536e')
    }

    function canopy(x,y,r,c) {
      box(x-8,y-11,16,22,'#17192a')
      box(x-7,y-10,14,20,'#253c45')
      oval(x+5,y+5,r,r,'#090e229c')
      oval(x,y,r*.8,r*.8,'#0b192c')
      for(let i=0;i<105;i++) {
        const a=random(0,tau), d=r*Math.sqrt(random())
        const px=x+d*Math.cos(a),py=y+d*Math.sin(a),s=random(.1,.32)*r
        const hue=random(161,208), light=random(6,23) + (x-px)*.48
        oval(px,py,s,s*.86,'hsl('+hue+',56%,'+light+'%)')
        oval(px-s*.35,py-s*.32,s*.68,s*.48,c+'35')
        line([px-s*.4,py-s*.7,px-s*.65,py-s*.25,px-s*.77,py-s*.5],.7,'#adfff232')
        line([px+s*.32,py-s*.32,px+s*.1,py+s*.1],.85,'#d7ffff30')
      }
      glow(x-r*.74,y-10,r,r*1.5,c,.16)
    }
    for(const [x,y,r,c] of [[15,39,13,cyan],[18,177,17,blue],[16,332,13,cyan],[19,450,15,rose],
          [18,608,15,rose],[22,706,19,cyan],[15,875,14,gold],[16,985,13,rose],[17,1052,16,blue],
          [15,1157,13,rose]])canopy(x,y,r,c)

    for(let i=0;i<10;i++) {
      const y=65+i*120,c=[cyan,blue,rose,gold,rose,cyan,blue,rose,cyan,rose][i]
      // Streetlamps light the pavement and the near side of the storefronts.
      box(3,y-1,14,6,'#05091b99')
      oval(14,y,4,4,'#111a31')
      oval(14,y,3.1,3.1,'#3b4765')
      box(4,y-1,11,2,'#485880')
      box(1,y-4,5,8,'#7f8fb2')
      box(1,y-3,4,6,'#f1ffff')
      glow(2,y,41,54,c,.47)
      glow(3,y,13,17,c,.83)
      glow(3,y,7,9,'#b4edff',.7)
    }
  }

  if(road)asphalt()
  else street()
  // Keep the fine grain visible even after mobile mipmapping.
  const final=g.getImageData(0,0,canvas.width,canvas.height)
  for(let i=0;i<final.data.length;i+=4) {
    const noise=(random()+random()-1)*(road?12:5)
    final.data[i]+=noise
    final.data[i+1]+=noise
    final.data[i+2]+=noise
  }
  g.putImageData(final,0,0)
  return canvas.toDataURL('image/webp',road ? .965 : .98).split(',')[1]
}

const browser=await chromium.launch({
  executablePath:process.env.CHROMIUM || (existsSync('/usr/bin/chromium')?'/usr/bin/chromium':undefined)
})
const folder=new URL('../drift/art/',import.meta.url)
try {
  const page=await browser.newPage()
  await mkdir(folder,{recursive:true})
  for (const name of ['asphalt']) {
    const bytes=Buffer.from(await page.evaluate(render,name),'base64')
    await writeFile(new URL(name+'.webp',folder),bytes)
  }
} finally {
  await browser.close()
}
