import { chromium } from 'playwright'
import { mkdir, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('../', import.meta.url)))

// All silhouettes and the reflections on them are drawn in plan view. Distances
// are in pixels from the longitudinal centreline and the top of the image.
function render(name) {
  const canvas = document.createElement('canvas')
  const icon = name === 'icon'
  const car = icon ? 'coupe' : name
  const race = car === 'coupe', taxi = car === 'taxi', van = car === 'van'
  canvas.width = icon ? 512 : 400
  canvas.height = icon ? 512 : 800
  const c = canvas.getContext('2d')
  c.lineCap = c.lineJoin = 'round'
  function paint(path, fill, edge, weight = 1) {
    if (fill) { c.fillStyle = fill; c.fill(path) }
    if (edge) { c.lineWidth = weight; c.strokeStyle = edge; c.stroke(path) }
  }
  function p(d, ...args) { paint(new Path2D(d), ...args) }
  function line(d, ink, w) { p(d, null, ink, w) }
  function box(x, y, w, h, radius, ...args) {
    const shape = new Path2D()
    shape.roundRect(x, y, w, h, radius)
    paint(shape, ...args)
  }
  function oval(x, y, rx, ry, ...args) {
    const shape = new Path2D()
    shape.ellipse(x, y, rx, ry, 0, 0, 2 * Math.PI)
    paint(shape, ...args)
  }
  function both(fn) {
    fn()
    c.save()
    c.scale(-1, 1)
    fn()
    c.restore()
  }
  function grad(g, shades) {
    shades.forEach((v, i) => g.addColorStop(i / (shades.length - 1), v))
    return g
  }
  function v(y, end, ...s) { return grad(c.createLinearGradient(0, y, 0, end), s) }
  function h(x, end, ...s) { return grad(c.createLinearGradient(x, 0, end, 0), s) }
  function radial(x, y, r, ...s) { return grad(c.createRadialGradient(x, y, 0, x, y, r), s) }
  function clip(d, fn) { c.save(); c.clip(new Path2D(d)); fn(); c.restore() }
  function shine(color, radius, fn) {
    c.save()
    c.shadowBlur = radius
    c.shadowColor = color
    fn()
    c.restore()
  }
  const [ink, shade, mid, light, gleam] = {
    coupe: ['#580e22', '#bf2213', '#ff4614', '#ff8028', '#ffe49c'],
    sedan: ['#2f0e54', '#750f84', '#b32eca', '#eb62f7', '#ffc0fc'],
    taxi: ['#6b3216', '#d67c09', '#ffc21a', '#ffdf37', '#fffab3'],
    van: ['#333d5b', '#788699', '#bdc8d6', '#e3e7ed', '#ffffff']
  }[car]
  const black = '#090f1a'
  const metal = h(-180, 180, '#2b3851', '#6f7997', '#283554', '#192a44', '#1d2340', '#606984', '#23172c')
  const base = h(-180, 180, ink, light, light, mid, mid, mid, mid, shade, ink)
  const glass = v(218, 371, '#0c182f', '#233960', '#304e79', '#142649', '#09132c')
  const sideGlass = h(117, 153, '#394f77', '#18293f', '#0b1325')
  if (icon) {
    c.fillStyle = v(0, 512, '#110c35', '#211854', '#0570ad')
    c.fillRect(0, 0, 512, 512)
    c.translate(252, 257)
    c.rotate(.55)
    for (let i = -10; i <= 10; i++) {
      const x = i * 48
      p('M' + x + ' -530 l12 0 -82 1000 h-46Z', i % 2 ? '#36fff534' : '#fddaff14')
    }
    p('M-191 -500 L-127 -500 L-208 500 H-323Z', '#3bf6ff')
    p('M203 -500 L329 -500 L249 500 H158Z', '#ff2172')
    c.translate(0, -209)
    c.scale(.93, .93)
  } else c.translate(200, 0)

  // Ground clearance, low-profile wheels, aerodynamic splitters.
  both(() => {
    for (const y of [122, 551]) {
      box(132, y, 46, 135, 14, black, '#050713', 4)
      line('M175 ' + (y + 13) + 'v104', '#3c3a4b', 3)
    }
    box(145, 210, 32, 384, 10, black)
  })
  if (race) {
    p('M-175 147 L-174 85 Q-172 53 -119 42 Q0 21 119 42 Q172 53 174 85 L175 147Z', metal, black, 6)
    p('M-168 676 L-159 745 L-119 760 Q0 776 119 760 L159 745 L168 676Z', '#141826', black, 4)
    for (let i = -2; i <= 2; i++) box(i * 29 - 3, 729, 6, 39 - Math.abs(i * 3), 2, '#4e4f65', black, 2)
    both(() => {
      box(86, 733, 39, 30, 6, metal, black, 3)
      oval(105, 759, 20, 7, '#050913', '#73839a', 3)
    })
  }
  const hull = race
    ? 'M0 39 Q101 40 136 57 Q161 70 164 112 L176 149 L180 218 L163 270 L159 479 L180 548 L179 659 L158 708 L152 737 Q119 753 0 754 Q-119 753 -152 737 L-158 708 L-179 659 L-180 548 L-159 479 L-163 270 L-180 218 L-176 149 L-164 112 Q-161 70 -136 57 Q-101 40 0 39Z'
    : van
      ? 'M0 35 Q139 35 159 56 Q174 66 174 117 L174 707 Q173 754 142 757 H-142 Q-173 754 -174 707 L-174 117 Q-174 66 -159 56 Q-139 35 0 35Z'
      : 'M0 35 Q104 35 143 55 Q164 68 169 111 L175 203 L167 264 L165 534 L173 592 L169 696 Q169 747 131 754 Q0 766 -131 754 Q-169 747 -169 696 L-173 592 L-165 534 L-167 264 L-175 203 L-169 111 Q-164 68 -143 55 Q-104 35 0 35Z'
  p(hull, base, black, 6)
  clip(hull, () => {
    p('M-180 480 H180 V770 H-180Z', v(492, 760, mid+'00', light+'66', mid, shade, ink))
    both(() => {
      p('M110 57 L157 73 L188 186 L172 331 L160 556 L186 618 L161 745 L126 740 Q143 556 142 392 Q149 111 110 57',
        h(126, 181, mid, light, shade, ink))
      p('M148 81 Q180 167 160 253 L156 159Z', gleam+'b0')
      line('M165 552 Q171 591 168 647', gleam, 4)
      line('M159 301 V498', ink+'cc', 4)
    })
    if (race) {
      both(() => {
        p('M140 107 L168 121 L179 169 V217 L161 290 L140 246 L127 192Z',
          h(130, 180, shade, light, mid, ink), shade, 2)
        p('M144 111 L157 117 L164 192 L151 235 L151 158Z', gleam+'a4')
        p('M147 453 L165 488 L184 547 L181 659 L139 696 L120 638Z', h(111, 178, shade, light, mid, ink))
        p('M138 499 L164 545 L170 596 L154 569 L133 531Z', gleam+'aa')
        p('M145 461 L162 467 L153 528 L133 547Z', black, shade, 3)
        p('M147 467 L155 469 L137 535Z', '#565977')
        for (let i=0;i<3;i++) p('M151 ' + (394+i*19) + 'l12 -7 v10 l-12 8Z', '#fdfbf1')
        for (let y of [155,210,542,626]) oval(168, y, 2.8, 2.8, '#5b170e')
      })
    }
    // Asymmetric cyan and magenta reflections from the two edges of the road.
    c.lineWidth = 13
    c.strokeStyle = h(-178, 178, '#8ffaffd9','#ffffff00','#ffffff00','#ffffff00','#ff5fa8ad')
    c.stroke(new Path2D(hull))
  })
  if (race) {
    both(() => {
      p('M160 264 L175 247 L173 523 L160 502Z', '#111521', black, 3)
      line('M168 287 V472', '#666780', 3)
      line('M174 326 V421', light, 3)
    })
  }

  // Front fascia, DRLs, engine bay.
  const bonnet = van ? 'M-130 68 Q0 40 130 68 L137 145 Q0 123 -137 145Z' :
    'M-112 90 Q0 71 112 90 L133 249 Q0 207 -133 249Z'
  p(bonnet, v(65, 257, light, mid, mid, shade), shade, 3)
  both(() => {
    if (!van) {
      p('M95 96 L127 229 L105 209 L79 100Z', shade+'a0')
      p('M102 95 L131 233 L122 204 L91 101Z', gleam+'ba')
      line('M72 207 Q85 211 116 219', gleam+'8e', 2)
    }
  })
  if (race) {
    // Offset carbon stripe with a cream pinstripe.
    function stripe(d) {
      clip(d, () => {
        box(-60, 35, 29, 714, 0, '#161b2c')
        box(-26, 35, 6, 714, 0, '#fff2d6')
      })
    }
    stripe(bonnet)
    p('M-85 122 Q0 114 85 122 L68 177 L50 188 H-50 L-68 177Z', '#ac2415', ink, 3)
    p('M-80 126 Q0 118 80 126 L65 172 H-65Z', black)
    for (let i=0;i<3;i++) {
      const x=75-i*5, y=131+i*14
      p('M-'+x+' '+y+'h'+x*2+'l-5 7h-'+(x*2-10)+'Z', v(y,y+8,'#565e77','#1e2134'))
    }
    line('M-58 188 H58', light, 4)
    p('M-91 46 Q0 37 91 46 L79 59 Q0 53 -79 59Z', black)
    line('M-70 66 Q0 58 70 66', gleam, 3)
    both(() => {
      p('M81 61 Q123 58 143 75 L155 116 L107 92Z', '#1c1724', ink, 4)
      p('M97 66 L139 79 L146 99 L116 85Z', '#55719b')
      shine('#9aeaff', 19, () => {
        line('M97 67 L136 79 L147 99', '#9ffbff', 10)
        line('M95 65 L135 77 L146 97', '#ffffff', 6)
      })
      line('M110 84 L133 92', '#c4f7ff', 5)
      p('M139 55 L154 60 L171 109 L154 92Z', black)
    })
  } else {
    p('M-90 46 Q0 35 90 46 L83 63 Q0 56 -83 63Z', '#1c2433', '#8b90ac', 3)
    both(() => {
      p('M92 52 Q137 52 155 79 L154 108 L102 80Z', '#2d4056', ink, 3)
      shine('#8fbaff', 12, () => {
        p('M100 56 Q142 58 149 81 L149 94 L104 75Z', v(52, 97, '#ffffff','#dbf8ff','#8db2d5'))
      })
      p('M145 72 L155 79 V92 L148 86Z', '#ffaf25')
    })
  }

  // Convex windscreen, reflected ribbons of light and swept glasshouse.
  const frontGlass = van
    ? 'M-152 160 Q-131 132 0 132 Q131 132 152 160 L136 292 Q0 272 -136 292Z'
    : 'M-134 258 Q-121 223 0 223 Q121 223 134 258 L108 377 Q0 353 -108 377Z'
  p(frontGlass, van ? v(132,292,'#101d35','#2d4773','#11203b') : glass, black, 9)
  clip(frontGlass, () => {
    both(() => {
      const dash = van ? 140 : 232
      p('M0 '+dash+'q115 0 145 32 v-58 H0Z', '#020a18ae')
      line('M5 '+dash+'q96 0 130 30', '#637da5b3', 3)
      line('M110 '+(dash+30)+'l-20 100', '#8eb8ef49', 6)
    })
    p('M-170 202 L70 129 L123 160 L-157 315Z', '#77c9fa46')
    p('M-154 336 L153 160 L157 217 L-146 394Z', '#81c8fd27')
    p('M-151 316 L145 148 L150 159 L-152 333Z', '#c3e3ff35')
    p('M153 129 L99 387 H167Z', '#ff85cb3d')
    line(van ? 'M-120 159 L34 142 M28 158 L120 151' : 'M-108 256 L28 233 M18 252 L110 248', '#0a1028b0', 4)
  })
  line(van ? 'M-149 160 Q-128 130 0 130 Q128 130 149 160' : 'M-132 255 Q-113 220 0 220 Q113 220 132 255', gleam, 3)
  both(() => {
    const y = van ? 208 : 289
    p('M145 '+y+'l34 -6 l14 11 l-3 15 l-42 -9Z', black, black, 3)
    p('M156 '+y+'q26 -12 36 6 l-4 9 l-31 -6Z', v(y-3,y+13,gleam,mid,shade))
    if (van) {
      p('M157 191 L140 292 L146 374 H162 L166 198Z', sideGlass, black, 5)
    } else {
      p('M142 273 Q114 349 113 403 L114 522 L133 584 L146 548 L151 388Z', sideGlass, black, 5)
      p('M141 311 L121 403 L142 377Z', '#789cca88')
      p('M118 443 L146 412 L143 467 L120 502Z', '#59779973')
      p('M115 425 L149 412 L148 439 L115 447Z', black)
      line('M143 329 L147 413 M147 445 L141 546', '#91b3da', 2)
      line('M158 377 V402', black, 5)
      if (!race) line('M157 507 V532', black, 5)
    }
  })
  if (van) {
    // Tall boxed cargo roof, pressed ribs and rear door caps.
    box(-141, 282, 282, 440, 16, h(-141,141,shade,light,light,light,mid,shade), shade, 5)
    box(-128, 292, 256, 415, 13, v(292,707,gleam,light,mid,light), '#f3ffff', 4)
    for (let i=-3;i<=3;i++) {
      box(i*32-8,405,16,254,8,'#a7b3c9')
      box(i*32-10,403,13,251,7,'#ebf3fc')
    }
    line('M-110 374 H110', '#adbaca', 3)
    line('M0 723 V754', '#637086', 4)
    box(-163,742,326,23,7,metal,black,4)
    box(-39,745,78,11,2,'#ced4dd')
    both(() => box(134,685,29,60,8,'#bc1535',black,3))
    both(() => box(139,703,18,37,5,'#ff5770'))
  } else {
    const roof = race
      ? 'M-104 372 Q-89 356 0 356 Q89 356 104 372 L110 518 Q0 509 -110 518Z'
      : 'M-104 372 Q-89 356 0 356 Q89 356 104 372 L111 548 Q0 526 -111 548Z'
    p(roof, h(-112,112,shade,light,mid,mid,mid,mid,shade), ink, 4)
    clip(roof, () => {
      p('M-107 356 L116 349 L116 398 L-105 440Z', '#fff3d127')
      line('M-94 376 Q0 350 94 376', gleam, 5)
      line('M-97 376 L-98 532 M98 376 L97 532', light, 4)
      if (race) {
        box(-60, 350, 29, 180, 0, '#161b2c')
        box(-26, 350, 6, 180, 0, '#fff2d6')
      }
    })
    if (taxi) {
      for (let i=-5; i<=4; i++) {
        for (let j=0; j<2; j++) box(i*19,382+j*19,19,19,0, (i+j)%2===0 ? '#181628' : '#ffeb9b')
      }
      box(-66,443,132,52,10,'#201711')
      box(-63,438,126,45,8,'#fff6b8',shade,3)
      c.font = '900 39px sans-serif'
      c.textAlign='center'
      c.fillStyle=black
      c.fillText('TAXI',0,475)
    } else if (!race) {
      box(-88,382,176,77,13,v(382,459,'#304365','#161a35'),black,5)
      p('M-83 433 L18 386 H61 L-81 456Z','#6277a666')
    }
    const rear = race
      ? 'M-104 516 Q0 497 104 516 L128 622 Q121 646 0 646 Q-121 646 -128 622Z'
      : 'M-105 541 Q0 524 105 541 L126 630 Q113 653 0 653 Q-113 653 -126 630Z'
    p(rear,v(511,652,'#0c182b','#203454','#101725'),black,8)
    clip(rear, () => {
      if (race) {
        line('M-92 523 L77 635 M92 523 L-77 635', '#a2b5d142', 9)
        line('M-78 539 H78 M-83 586 H83', '#03142776', 8)
      } else {
        for (let y=551; y<650; y+=12) line('M-125 '+y+'h250', '#8ca7c347', 2)
      }
      p('M-145 586 L68 500 L136 511 L-110 636Z', '#99c4ff24')
      p('M-100 493 L-112 652 H-156 V496Z', '#73cdff55')
      p('M98 498 L115 641 H150 V496Z', '#ff64ce36')
      line('M-98 619 Q0 633 98 619','#a0e3ff52',3)
    })
    both(() => {
      line('M122 558 L145 639 L134 693', ink,3)
      line('M127 564 L149 641', light,4)
    })
    p('M-144 695 Q0 722 144 695 L136 729 Q0 751 -136 729Z', black)
    box(-38,718,76,15,3,'#222334','#6a8195',2)
    both(() => {
      p('M48 710 L144 692 L139 726 L54 731Z', '#8a1036', black, 3)
      shine('#ff2747',17,() => {
        line('M53 716 L137 704 L135 715 L66 725', '#ff1035', 11)
        line('M56 713 L135 702', '#ffb49a', 5)
      })
    })
    if (race) {
      clip(hull, () => {
        box(-60,648,29,57,0,'#161b2c')
        box(-26,648,6,57,0,'#fff2d6')
      })
      both(() => {
        p('M70 644 H88 L103 690 H82Z', black)
        box(74,651,18,30,3,metal)
      })
      p('M-171 653 Q0 674 171 653 L174 687 Q0 711 -174 687Z',v(654,697,'#526579','#172034','#070d18'),black,4)
      line('M-162 660 Q0 679 162 660', '#7888aa',4)
      line('M-150 686 Q0 703 150 686', '#65637d',3)
      both(() => {
        p('M160 645 L175 640 L181 693 L163 702Z', black, '#161331', 3)
        line('M174 646 L179 687', light, 4)
        line('M147 661 L151 678', '#fdfbf1', 4)
      })
    }
  }
  return canvas.toDataURL('image/png').split(',')[1]
}

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || '/usr/bin/chromium',
  args: ['--disable-gpu']
})
try {
  const page = await browser.newPage()
  await mkdir('drift/art', { recursive: true })
  for (const id of ['icon']) {
    const data = await page.evaluate(render, id)
    await writeFile('drift/art/' + id + '.png', Buffer.from(data, 'base64'))
  }
} finally {
  await browser.close()
}
