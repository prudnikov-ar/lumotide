import { chromium } from 'playwright'
import { build } from 'esbuild'
import { mkdir, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('../', import.meta.url)))
const bundle = await build({
  entryPoints: ['Tools/creatures.ts'], bundle: true, globalName: 'art',
  format: 'iife', write: false
})
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || '/usr/bin/chromium',
  args: ['--disable-gpu']
})
try {
  const page = await browser.newPage()
  await page.addScriptTag({ content: bundle.outputFiles[0].text })
  await mkdir('game/art', { recursive: true })
  await mkdir('game/art/perks', { recursive: true })
  const ids = await page.evaluate(() => art.perks)
  for (const id of ['icon', ...ids]) {
    const png = await page.evaluate(id => {
      const canvas = document.createElement('canvas')
      canvas.width = canvas.height = id === 'icon' ? 512 : 200
      const c = canvas.getContext('2d')
      if (id === 'icon') art.icon(c)
      else art.medallion(c, id)
      return canvas.toDataURL('image/png').split(',')[1]
    }, id)
    const name = id === 'icon' ? 'icon' : 'perks/' + id
    await writeFile('game/art/' + name + '.png', Buffer.from(png, 'base64'))
  }
  for (const [name, size, radius] of [
    ['jelly', 512, 100], ['pearl', 128, 16], ['bumper', 256, 64], ['urchin', 192, 48]
  ]) {
    const png = await page.evaluate(({ name, size, radius }) => {
      const canvas = document.createElement('canvas')
      canvas.width = canvas.height = size * 4
      const c = canvas.getContext('2d')
      c.imageSmoothingQuality = 'high'
      for (let i = 0; i < 16; i++) {
        const x = (i % 4 + .5) * size
        const y = (Math.floor(i / 4) + .5) * size
        art[name](c, x, y, radius, i * (1.8 / 16))
      }
      return canvas.toDataURL('image/png').split(',')[1]
    }, { name, size, radius })
    await writeFile('game/art/' + name + '.png', Buffer.from(png, 'base64'))
  }
} finally {
  await browser.close()
}
