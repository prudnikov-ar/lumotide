import { chromium } from '@playwright/test'
import { build } from 'esbuild'
import { mkdir, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const bundle = await build({
  entryPoints: [fileURLToPath(new URL('reef.ts', import.meta.url))],
  write: false, format: 'iife', bundle: true, globalName: 'reef'
})
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined)
})
try {
  const page = await browser.newPage()
  await page.addScriptTag({ content: bundle.outputFiles[0].text })
  const data = await page.evaluate(() => {
    const canvas = document.createElement('canvas')
    canvas.width = 1000
    canvas.height = 1900
    const ctx = canvas.getContext('2d', {alpha: false})
    ctx.scale(2.5, 2.5)
    reef.paint(ctx)
    return canvas.toDataURL('image/webp', 0.96)
  })
  const folder = new URL('../game/art/', import.meta.url)
  await mkdir(folder, {recursive: true})
  await writeFile(new URL('reef.webp', folder), Buffer.from(data.split(',')[1], 'base64'))
} finally {
  await browser.close()
}
