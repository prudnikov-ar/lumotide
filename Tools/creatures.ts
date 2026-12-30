// Artwork is authored at radius 100, then scaled to the physical hit radius.
// The small creatures use cached transparent layers to avoid per-frame path
// tessellation and off-screen glow filters on mobile.
type Brush = CanvasRenderingContext2D
type Paint = string | CanvasGradient
const tau = Math.PI * 2

function stops(g: CanvasGradient, colors: string[]) {
  colors.forEach((v, i) => g.addColorStop(i / (colors.length - 1), v))
  return g
}
function wash(c: Brush, top: number, bottom: number, ...colors: string[]) {
  return stops(c.createLinearGradient(0, top, 0, bottom), colors)
}
function radial(c: Brush, x: number, y: number, r: number, ...colors: string[]) {
  return stops(c.createRadialGradient(x, y, 0, x, y, r), colors)
}
function oval(c: Brush, x: number, y: number, rx: number, ry: number, fill: Paint, angle = 0) {
  c.fillStyle = fill
  c.beginPath()
  c.ellipse(x, y, rx, ry, angle, 0, tau)
  c.fill()
}
function ring(c: Brush, radius: number, width: number, color: Paint) {
  c.strokeStyle = color
  c.lineWidth = width
  c.beginPath()
  c.arc(0, 0, radius, 0, tau)
  c.stroke()
}
function draw(c: Brush, d: string, fill: Paint, edge?: Paint, width = 1) {
  const shape = new Path2D(d)
  c.fillStyle = fill
  c.fill(shape)
  if (edge) {
    c.strokeStyle = edge
    c.lineWidth = width
    c.stroke(shape)
  }
}
function halo(c: Brush, r: number, color: string) {
  oval(c, 0, 0, r, r, radial(c, 0, 0, r, color+'df', color+'92', color+'49', color+'16', color+'00'))
}
function star(c: Brush, x: number, y: number, size: number, paint: Paint) {
  c.save()
  c.translate(x, y)
  c.scale(size / 100, size / 100)
  draw(c, 'M0 -100 C13 -28 26 -18 84 0 C26 18 13 28 0 100 C-13 28 -26 18 -84 0 C-26 -18 -13 -28 0 -100Z', paint)
  c.restore()
}
function layer(extent: number, resolution: number, paint: (c: Brush) => void) {
  let sprite: HTMLCanvasElement
  return (ctx: Brush) => {
    if (!sprite) {
      sprite = document.createElement('canvas')
      sprite.width = sprite.height = resolution
      const c = sprite.getContext('2d')!
      c.translate(resolution / 2, resolution / 2)
      c.scale(resolution / (extent * 2), resolution / (extent * 2))
      c.lineJoin = c.lineCap = 'round'
      paint(c)
    }
    ctx.drawImage(sprite, -extent, -extent, extent * 2, extent * 2)
  }
}
function place(c: Brush, x: number, y: number, r: number) {
  c.save()
  c.translate(x, y)
  c.scale(r / 100, r / 100)
  c.lineJoin = c.lineCap = 'round'
}

const pearlLight = layer(380, 240, c => halo(c, 378, '#ffb11a'))
const pearlShell = layer(138, 192, c => {
  ring(c, 114, 4, '#ffd18788')
  oval(c, 0, 0, 100, 100, radial(c, -28, -44, 150,
    '#fffbc9', '#ffdf53', '#ffb229', '#ed781d', '#fff36d'))
  ring(c, 98, 9, wash(c, -94, 94, '#ffffed', '#fff167', '#fffbd0'))
  draw(c, 'M-87 12 A88 88 0 0 1 77 -42 Q-37 -45 -87 12', '#fffde284')
  draw(c, 'M-45 67 Q27 91 77 17 Q55 93 -45 67', '#fff783')
  oval(c, -45, -59, 29, 13, '#ffffff', -.57)
  oval(c, -73, -29, 8, 8, '#ffffff')
  star(c, 5, 0, 88, '#ff8b14')
  star(c, 5, 0, 79, '#ffffec')
})
export function pearl(c: Brush, x: number, y: number, r: number, t: number) {
  place(c, x, y, r)
  const beat = t * tau / 1.8
  c.save()
  c.globalAlpha *= .8 + .2 * Math.sin(beat)
  pearlLight(c)
  c.restore()
  const pulse = 1 + .044 * Math.sin(beat)
  c.scale(pulse, pulse)
  pearlShell(c)
  const glint = Math.max(0, Math.sin(beat)) ** 4
  if (glint > .01) star(c, 74, -77, glint * 60, '#fffdeb')
  c.restore()
}

const anemoneBase = layer(192, 384, c => {
  halo(c, 190, '#06dfce')
  oval(c, 0, 0, 85, 85, '#0f6084')
  // Two staggered rings of tentacles with translucent, lit tips.
  for (let i = 0; i < 12; i++) {
    c.rotate(tau / 12)
    draw(c, 'M-21 -48 C-4 -80 -19 -96 3 -97 C25 -98 7 -65 21 -49Z',
      wash(c, -98, -48, '#99ffe7', '#20dacf', '#18618a'), '#126f89', 2)
    oval(c, 0, -89, 6, 4, '#d4fffc')
  }
  c.rotate(tau / 24)
  for (let i = 0; i < 12; i++) {
    c.rotate(tau / 12)
    draw(c, 'M-15 -41 C-11 -64 -28 -99 0 -100 C28 -100 11 -67 15 -41Z',
      wash(c, -100, -42, '#d1fff1', '#40f7d8', '#03c6b8', '#0664a3'), '#1a969a', 2.5)
    oval(c, -4, -93, 7, 3.8, '#f2fffc', -.29)
    draw(c, 'M-9 -80 Q0 -55 10 -81 L3 -43Z', '#aefff647')
  }
  ring(c, 57, 14, '#0c7087')
  ring(c, 58, 8, '#7affda')
  oval(c, 0, 0, 55, 55, radial(c, 0, 11, 65, '#21e3c6', '#0fb5ac', '#047c94', '#07456c'))
  ring(c, 46, 2.5, '#34eacc')
  for (let i = 0; i < 6; i++) {
    c.rotate(tau / 6)
    draw(c, 'M-7 -26 Q0 -51 7 -26 L0 -13Z', '#6fffe0')
  }
  oval(c, 0, 0, 9, 9, '#e1ffed')
})
export function bumper(c: Brush, x: number, y: number, r: number, t: number) {
  place(c, x, y, r)
  const phase = t * tau / 1.8
  const p = 1 + .026 * Math.sin(phase)
  c.scale(p, 2 - p)
  c.rotate(t * tau / 10.8)
  anemoneBase(c)
  c.restore()
}

const urchinBody = layer(167, 352, c => {
  halo(c, 166, '#ff1759')
  for (let i = 0; i < 10; i++) {
    c.rotate(tau / 10)
    draw(c, 'M-22 -49 L2 -87 L24 -50Z', wash(c, -87, -50, '#ff5473', '#ae1748'))
  }
  c.rotate(tau / 20)
  for (let i = 0; i < 10; i++) {
    c.rotate(tau / 10)
    draw(c, 'M-24 -47 Q-11 -65 0 -102 Q11 -66 24 -47Z',
      wash(c, -102, -46, '#ffcf99', '#ff5961', '#f6234b', '#a8164c'), '#ff4554', 2.7)
    draw(c, 'M-11 -65 L0 -102 L-3 -72Z', '#ffe6ad')
  }
  oval(c, 0, 0, 64, 64, radial(c, 0, 5, 69, '#251437', '#481140', '#b41649', '#ff345b'))
  ring(c, 62, 4, '#ff5a6c')
  for (let i = 0; i < 10; i++) {
    c.rotate(tau / 10)
    oval(c, 0, -54, 4, 4, '#ff8590')
  }
})
const urchinFace = layer(78, 144, c => {
  oval(c, 0, 7, 54, 44, radial(c, 0, 24, 49, '#190d2c', '#330e36', '#560e3c00'))
  for (let i = 0; i < 2; i++) {
    c.scale(-1, 1)
    draw(c, 'M-43 -17 L-7 4 C-15 33 -44 21 -43 -17', '#ff6633', '#4b0d35', 4)
    draw(c, 'M-42 -16 L-7 4 Q-25 16 -42 -16', '#fff8c0')
  }
  draw(c, 'M-15 27 Q0 15 15 27 Q0 23 -15 30', '#f2496b')
})
export function urchin(c: Brush, x: number, y: number, r: number, t: number) {
  place(c, x, y, r)
  c.save()
  c.rotate(-t * tau / 18)
  urchinBody(c)
  c.restore()
  c.translate(Math.sin(t * tau / 1.8) * 3, 0)
  c.rotate(Math.sin(t * tau / 1.8) * .075)
  urchinFace(c)
  c.restore()
}

const jellyGlow = layer(237, 300, c => halo(c, 235, '#57d7ff'))
const bell = layer(127, 448, c => {
  // Iridescent underskirt and the outer cap.
  draw(c, 'M-85 25 C-76 88 -43 80 -35 71 Q-4 100 27 72 Q67 87 85 25Z',
    wash(c, 25, 87, '#564cdc', '#a28df7', '#ffcff7'), '#b3f3ff', 5)
  const dome = 'M-101 20 C-99 -62 -61 -101 -1 -101 C58 -101 100 -59 101 17 C102 48 78 64 59 51 Q36 77 5 61 Q-16 78 -52 55 Q-78 69 -94 47 Q-101 35 -101 20Z'
  draw(c, dome, wash(c, -102, 74, '#adfff8', '#e4ffff', '#fff8ff', '#d2f3ff', '#81c5ff'), '#e0fffd', 5)
  c.save()
  c.clip(new Path2D(dome))
  oval(c, 12, 16, 125, 125, radial(c, 12, 16, 115, '#ffffff00', '#ffffff00', '#6bb5f80c', '#70caf547', '#04c6f98d'))
  oval(c, -75, 38, 63, 63, radial(c, -75, 38, 63, '#ed96ea72', '#ffb2eb00'))
  oval(c, 75, 38, 63, 63, radial(c, 75, 38, 63, '#ed96ea72', '#ffb2eb00'))
  draw(c, 'M-94 -24 C-88 -99 38 -146 84 -40 C37 -79 -35 -48 -94 -24Z', '#ffffff42')
  draw(c, 'M-92 23 Q-79 51 -52 38 Q-19 63 3 47 Q41 63 59 35 Q78 52 96 24 Q91 79 53 73 L-88 84Z', '#86c5ff5a')
  draw(c, 'M-83 -25 C-72 -67 -34 -91 0 -88 C13 -86 -7 -66 -26 -62 Q-55 -54 -66 -31 C-73 -14 -86 -14 -83 -25', '#ffffff')
  oval(c, -78, -8, 4, 6, '#ffffff')
  oval(c, 11, -81, 10, 5, '#ffffffdc')
  oval(c, 78, 20, 6, 9, '#e8ffff', .5)
  draw(c, 'M-94 19 Q-87 52 -59 45 C-74 57 -96 54 -94 19Z', '#fff')
  draw(c, 'M56 45 Q89 48 95 14 Q96 60 56 45Z', '#fff')
  c.restore()
  // A warm star in the jelly's cap echoes the pearl motif.
  oval(c, 62, -65, 37, 37, radial(c, 62, -65, 37, '#ffb32aff', '#ffc74660', '#ff9d2800'))
  c.save()
  c.translate(62, -66)
  c.rotate(.31)
  draw(c, 'M-3 -25 Q0 -31 3 -25 Q8 -7 21 -4 Q31 0 21 4 Q10 6 3 23 Q0 32 -4 23 Q-8 9 -21 4 Q-30 0 -21 -4 Q-7 -8 -3 -25Z',
    wash(c, -23, 24, '#ffe567', '#ffbf35', '#ff8847'), '#fffef3', 4)
  star(c, -2, -2, 12, '#fffdd6')
  c.restore()
  star(c, 39, -78, 8, '#fffceb')
  star(c, 78, -39, 7, '#fffceb')
})
const bigEye = layer(30, 96, c => {
  oval(c, 0, 0, 16.8, 22.7, '#ffffffc9')
  oval(c, 0, -1, 15, 21, wash(c, -21, 21, '#121e48', '#091c43', '#106096'))
  oval(c, 0, 0, 12.5, 17.5, '#131c46')
  oval(c, -4.5, -9.5, 6, 6.6, '#ffffff')
  oval(c, 6, 5, 2.8, 3.2, '#c2ffff')
  draw(c, 'M-10 10 Q0 18 10 10 Q0 25 -10 10Z', '#73eafa')
})
const cheeks = layer(87, 208, c => {
  for (let i = 0; i < 2; i++) {
    c.scale(-1, 1)
    oval(c, 60, 19, 23, 17, radial(c, 60, 19, 20, '#ff7ba7cc', '#ff78ae88', '#ff9ac000'))
    oval(c, 60, 19, 12, 6, '#ff8cb4')
    oval(c, 56, 17, 3, 1.7, '#ffedf0')
  }
})

function tentacles(c: Brush, t: number, thrust: number) {
  // The wisps bend in travelling waves, stretching and straightening in flight.
  const icy = wash(c, 44, 197, '#76c0ff', '#a1f7ff', '#f4cfff')
  const lilac = wash(c, 42, 168, '#8082f9', '#ec9ffd', '#b3f4ff')
  const glimmer = wash(c, 40, 210, '#f3feff', '#cefbffac', '#ffffff20')
  const wave = 1 - thrust * .64
  for (const i of [-2, 0, 2, -1, 1]) {
    const thin = Math.abs(i) !== 1
    const a = i * 33
    const offset = t * tau / 1.8 - i * .83 + 1.25
    const bend = Math.sin(offset) * wave * 21
    const end = a + 25 * wave * Math.sin(offset + 2.45) - i * 9 * thrust
    const reach = 175 - Math.abs(i) * 19 + Math.sin(offset + 1.2) * 9 + thrust * 45
    const s = reach - 45
    const width = thin ? 8 : 18
    c.beginPath()
    c.moveTo(a * .8, 42)
    const inflection = a + bend * .62
    c.bezierCurveTo(a - bend, 42 + s * .28, inflection + bend * .84, 42 + s * .35, inflection, 42 + s * .6)
    c.bezierCurveTo(inflection - bend * .84, 42 + s * .85, end - Math.cos(offset) * wave * 16, reach - 13, end, reach)
    c.strokeStyle = thin ? lilac : icy
    c.lineWidth = width
    c.stroke()
    c.lineWidth = width * .45
    c.strokeStyle = glimmer
    c.stroke()
    if (thin) {
      oval(c, end, reach, 6, 6, '#b8f3ff')
      oval(c, end - 1, reach - 1, 3, 3, '#ffffff')
    }
  }
}

export function jelly(c: Brush, x: number, y: number, r: number, t: number, vx = 0, vy = 0) {
  place(c, x, y, r)
  const speed = Math.hypot(vx, vy)
  const thrust = Math.min(1, speed / 660)
  const bob = Math.sin(t * tau / 1.8)
  jellyGlow(c)
  c.save()
  c.rotate(Math.atan2(vx, 84 - vy))
  tentacles(c, t + .1 * thrust, thrust)
  c.restore()
  // Only tilt the cap slightly so its face stays readable even when diving.
  c.rotate(vx / (speed + 220) * .46 + .048 * Math.sin(t * tau / 1.8))
  const breath = bob * .046 * (1 - thrust)
  c.scale(1 + breath, 1 - breath)
  bell(c)
  c.translate(vx / (speed + 250) * 8, vy / (speed + 250) * 10 + bob * 1.7)
  cheeks(c)
  const blink = Math.min(1, Math.abs((t % 1.8) - 1.35) * 10 + thrust)
  for (let i = -1; i <= 1; i += 2) {
    c.save()
    c.translate(i * 35, -2)
    c.scale(1, Math.max(.09, blink))
    bigEye(c)
    c.restore()
  }
  if (speed > 370) {
    oval(c, 0, 18, 7, 9, '#18204f')
    oval(c, 0, 22, 4.5, 3.5, '#ef80b7')
  } else {
    c.beginPath()
    c.moveTo(-10, 12)
    c.quadraticCurveTo(0, 27, 10, 12)
    c.lineWidth = 5.5
    c.strokeStyle = '#132450'
    c.stroke()
  }
  c.restore()
}

export function icon(c: Brush) {
  c.fillStyle = wash(c, 0, 512, '#0aaab7', '#154381', '#111344')
  c.fillRect(0, 0, 512, 512)
  draw(c, 'M0 0 H315 L0 203 M400 0 H512 L0 456 V340', '#5efbf61f')
  star(c, 46, 277, 20, '#aaffff')
  star(c, 422, 344, 29, '#ffd773')
  star(c, 461, 303, 13, '#fefff7')
  star(c, 84, 85, 23, '#fff')
  jelly(c, 256, 201, 160, 0)
}

const accents = {
  magnet: ['#ff96cd', '#eb3477', '#500e53'],
  pulse: ['#97ffba', '#08e3aa', '#133c59'],
  spark: ['#fff793', '#ffaf1d', '#70214c'],
  jet: ['#ffbc74', '#ff5555', '#601e55'],
  lens: ['#94ffec', '#12cfec', '#0b3576'],
  air: ['#b2e8ff', '#66a7ff', '#2f247b'],
  shell: ['#efceff', '#ba7dff', '#451794'],
  tide: ['#8fffff', '#3ac2ff', '#173691'],
  echo: ['#ffa4ff', '#eb52ff', '#63196b'],
  crown: ['#fff8a8', '#ffc332', '#81285a']
}
export const perks = Object.keys(accents)

export function medallion(c: Brush, id: keyof typeof accents) {
  const [light, main, dark] = accents[id]
  c.translate(100, 100)
  c.lineCap = c.lineJoin = 'round'
  // Scalloped nacre edge and a deep coloured, domed centre.
  halo(c, 100, main)
  for (let i = 0; i < 16; i++) {
    c.rotate(tau / 16)
    oval(c, 0, -72, 17.5, 18.5, wash(c, -91, -69, light, main))
  }
  oval(c, 0, 0, 83, 83, radial(c, 0, 65, 140, main, dark, '#131c49'))
  ring(c, 80, 5, wash(c, -85, 85, '#fff', light, dark, light))
  draw(c, 'M-72 -12 A74 74 0 0 1 61 -42 Q-25 -45 -72 -12', '#ffffff2b')
  const nacre = wash(c, -53, 56, '#ffffff', light, main)
  const trim = '#ffffee'
  switch (id) {
    case 'magnet':
      c.rotate(.49)
      draw(c, 'M-50 -43 H-18 V0 A18 18 0 0 0 18 0 V-43 H50 V0 A50 50 0 0 1 -50 0Z', nacre, trim, 4)
      draw(c, 'M-50 -43 H-18 V-23 H-50Z M18 -43 H50 V-23 H18Z', '#f9ffff')
      draw(c, 'M-48 -22 H-19 V-16 H-48Z M19 -22 H48 V-16 H19Z', dark)
      star(c, 1, -60, 16, '#ffe178')
      break
    case 'pulse':
      ring(c, 48, 7, main)
      ring(c, 34, 5, light)
      star(c, 0, 0, 52, trim)
      for (let i = 0; i < 4; i++) {
        c.rotate(tau / 4)
        oval(c, 0, -52, 8, 8, '#fff')
      }
      break
    case 'spark':
      draw(c, 'M7 -54 L40 -54 L8 -9 H42 L-21 59 L-9 10 H-41Z', nacre, trim, 5)
      star(c, -38, -36, 16, '#fff')
      star(c, 39, 32, 13, light)
      break
    case 'jet':
      c.rotate(.66)
      draw(c, 'M-15 28 L0 66 L15 28Z', '#ffce43', '#ff8b38', 4)
      draw(c, 'M-17 1 Q-48 12 -46 41 L-17 28Z M17 1 Q48 12 46 41 L17 28Z', main, light, 3)
      draw(c, 'M-22 25 Q-34 -37 0 -62 Q34 -37 22 25Z', nacre, trim, 4)
      oval(c, 0, -16, 13, 13, dark)
      oval(c, 3, -19, 6, 6, '#52e8ff')
      break
    case 'lens':
      ring(c, 51, 7, main)
      ring(c, 33, 5, main)
      draw(c, 'M0 0 L-8 -52 A52 52 0 0 1 39 -36Z', light)
      draw(c, 'M-5 -3 L37 -41 L44 -34 L5 4Z', '#ffffff')
      oval(c, 0, 0, 10, 10, '#fff')
      oval(c, -27, 21, 10, 10, '#ffe275')
      break
    case 'air':
      for (const [x, y, r] of [[-17, 15, 34], [29, -26, 21], [-22, -38, 12]]) {
        oval(c, x, y, r, r, wash(c, y - r, y + r, light, dark, main))
        c.save()
        c.translate(x, y)
        ring(c, r, 5, light)
        oval(c, -r * .33, -r * .42, r * .34, r * .17, '#fff', -.66)
        c.restore()
      }
      break
    case 'shell':
      draw(c, 'M-14 40 Q-79 -2 -47 -22 Q-44 -44 -19 -40 Q0 -64 19 -40 Q44 -44 47 -22 Q79 -2 14 40Z', nacre, trim, 5)
      draw(c, 'M-9 33 L-49 -26 L-37 -27Z M9 33 L49 -26 L37 -27Z M-4 30 L-23 -43 L-12 -43Z M4 30 L23 -43 L12 -43Z', dark+'88')
      oval(c, 0, 37, 17, 14, trim)
      break
    case 'tide':
      draw(c, 'M-54 19 C-23 13 -28 -55 24 -41 Q45 -38 52 -17 Q27 -30 16 -9 Q7 18 48 13 Q40 38 16 42 Q-29 54 -54 19Z', nacre, trim, 4)
      draw(c, 'M-44 20 C-11 20 -15 -31 29 -41 Q-2 -23 -1 4 Q3 30 38 20 Q0 55 -44 20Z', main)
      oval(c, -30, -33, 8, 8, trim)
      break
    case 'echo':
      oval(c, -40, 0, 14, 14, trim)
      for (const [x, s] of [[-23, 24], [-3, 37], [19, 48]]) {
        c.strokeStyle = x < 0 ? trim : light
        c.lineWidth = 12
        c.beginPath()
        c.moveTo(x, -s)
        c.quadraticCurveTo(x + s, 0, x, s)
        c.stroke()
      }
      break
    case 'crown':
      draw(c, 'M-54 -26 L-24 -6 L0 -43 L24 -6 L54 -26 L42 31 H-42Z', nacre, trim, 5)
      for (const x of [-53, 0, 53]) oval(c, x, x ? -26 : -45, 8, 8, light)
      draw(c, 'M-39 39 H39 V47 H-39Z', light)
      draw(c, 'M0 -12 L11 4 L0 20 L-11 4Z', '#f14b8d')
      break
  }
  oval(c, -48, -63, 16, 4, '#fff', -.65)
  star(c, 62, 52, 16, '#fff')
}
