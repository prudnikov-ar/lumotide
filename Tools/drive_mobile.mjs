import { chromium } from '@playwright/test'
import { mkdir } from 'node:fs/promises'
import { existsSync } from 'node:fs'
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined),
  args: ['--enable-unsafe-swiftshader']
})
try {
 const w=390,h=844
 const page=await browser.newPage({viewport:{width:w,height:h},deviceScaleFactor:1,isMobile:true,hasTouch:true})
 const errors=[]
 page.on('console',m=>{ if(m.type()==='error')errors.push(m.text()); if(m.type()!=='warning')console.log(m.text().slice(0,200))})
 page.on('pageerror',e=>{errors.push(e.message);console.error(e.message)})
 await page.goto(process.argv[2]||'http://127.0.0.1:4311/drift/')
 await page.locator('#status').waitFor({state:'hidden',timeout:90000})
 const cdp=await page.context().newCDPSession(page)
 const wait=ms=>page.waitForTimeout(ms)
 const touch=async(type,...points)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints:points})
 const folder=process.argv[3]||'build/drift'
 await mkdir(folder,{recursive:true})
 async function snap(name,ms=0){
   if(ms) await wait(ms)
   await page.screenshot({path:folder+'/'+name+'.png'})
   console.log(name)
 }
 await snap('title',1000)
 await page.touchscreen.tap(200,720)
 await snap('race',250)
 await touch('touchStart',{x:78,y:640})
 await snap('turn',200)
 await touch('touchEnd')
 await snap('crash',4700)
 await page.touchscreen.tap(195,560)
 await wait(350)
 await page.touchscreen.tap(350,41)
 await snap('pause',500)
 if(errors.length)throw Error(errors.join('\n'))
} finally { await browser.close() }
