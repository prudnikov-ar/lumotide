import { chromium } from '@playwright/test'
import { mkdir } from 'node:fs/promises'
import { existsSync } from 'node:fs'

const browser=await chromium.launch({
  executablePath:existsSync('/usr/bin/chromium')?'/usr/bin/chromium':undefined,
  args:['--enable-unsafe-swiftshader']
})
try {
 const page=await browser.newPage({viewport:{width:390,height:844},deviceScaleFactor:1,isMobile:true,hasTouch:true})
 const errors=[]
 page.on('console',m=>{console.log(m.text().slice(0,240)); if(m.type()==='error')errors.push(m.text())})
 page.on('pageerror',e=>{errors.push(e.message); console.error(e.message)})
 await page.goto(process.argv[2]||'http://127.0.0.1:4311/')
 await page.locator('#status').waitFor({state:'hidden',timeout:90000})
 const cdp=await page.context().newCDPSession(page)
 const canvas=page.locator('canvas')
 const b=await canvas.boundingBox()
 const pos=(x,y)=>({x:b.x+x*b.width/400,y:b.y+y*b.height/760})
 const tap=async(x,y)=>{const p=pos(x,y); await page.touchscreen.tap(p.x,p.y)}
 const touch=async(type,...points)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints:points})
 const wait=ms=>page.waitForTimeout(ms)
 await mkdir('build/test',{recursive:true})
 async function snap(name,ms=650){
   await wait(ms)
   await page.screenshot({path:'build/test/'+name+'.png'})
   console.log(name)
 }
 await snap('title',1800)
 await tap(200,563)
 await snap('first')
 await touch('touchStart',pos(190,450))
 await touch('touchMove',pos(234,540))
 await snap('aim')
 await touch('touchEnd')
 await snap('flight',500)
 await wait(2600)
 await touch('touchStart',pos(190,450))
 await touch('touchMove',pos(248,369))
 await wait(150)
 await touch('touchEnd')
 await snap('choice',3600)
 await tap(180,266)
 await snap('next')
 await tap(359,44)
 await snap('pause')
 await tap(200,497)
 await snap('guide')
 if(errors.length)throw Error(errors.join('\n'))
} finally { await browser.close() }
