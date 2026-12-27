/* Shared deterministic pixel-crisp isometric meadow renderer for Buzzness Tycoon
 * 0.5.0 ("The Daily Buzz") Steam store & library capsules.
 *
 * Uses the real sprites/*.png assets with nearest-neighbour integer scaling only,
 * plus exact pixel-art ports of:
 *   - src/sky.zig         (sunset sky gradient, sun, clouds, stars, twilight wash)
 *   - src/meadow_art.zig  (softened grass tile variants + upgraded Royal Beehive)
 *   - src/season_art.zig  (village cottages, Bee TV studio, butterflies, petals)
 *   - src/ui/reporters.zig (Bea Buzz 18x18 portrait)
 *   - src/guest_art.zig   (Meadow Guests 16x16 sprites + pixel heart)
 */

window.BuzzMeadow = (() => {
  'use strict';

  // Catppuccin Mocha palette (from src/theme.zig)
  const C = {
    rosewater: '#f5e0dc',
    flamingo:  '#f2cdcd',
    pink:      '#f5c2e7',
    mauve:     '#cba6f7',
    red:       '#f38ba8',
    maroon:    '#eba0ac',
    peach:     '#fab387',
    yellow:    '#f9e2af',
    green:     '#a6e3a1',
    teal:      '#94e2d5',
    sky:       '#89dceb',
    sapphire:  '#74c7ec',
    blue:      '#89b4fa',
    lavender:  '#b4befe',
    text:      '#cdd6f4',
    surface1:  '#45475a',
    surface0:  '#313244',
    base:      '#1e1e2e',
    mantle:    '#181825',
    crust:     '#11111b',
  };

  // Deterministic PRNG (mulberry32)
  function rng(seed) {
    let a = seed >>> 0;
    return () => {
      a |= 0;
      a = (a + 0x6d2b79f5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function makeOffscreen(w, h) {
    const c = document.createElement('canvas');
    c.width = w;
    c.height = h;
    const ctx = c.getContext('2d');
    ctx.imageSmoothingEnabled = false;
    return { canvas: c, ctx };
  }

  // Exact isoToXY from src/utils.zig (32x32 tiles)
  function isoToXY(i, j, offsetX, offsetY, scale) {
    const halfW = (32 * scale) / 2;
    const quarterH = (32 * scale) / 4;
    return {
      x: Math.round((i - j) * halfW - halfW + offsetX),
      y: Math.round((i + j) * quarterH + offsetY),
    };
  }

  // ---- Pixel art stamp helpers ---------------------------------------------

  const MEADOW_PALETTE = {
    g: '#5caa83', l: '#b6ec9c', d: '#477a72', p: '#9298ae', w: '#dcdde3',
    b: '#452d40', a: '#c67949', y: '#ffc857', h: '#ffef9a', o: '#884c46',
    v: '#409eb4', u: '#475482', r: '#f27793', t: '#72ebde',
  };

  function stampRows(ctx, ox, oy, rows, palette, px = 1) {
    for (let j = 0; j < rows.length; j++) {
      const row = rows[j];
      for (let i = 0; i < row.length; i++) {
        const col = palette[row[i]];
        if (!col) continue;
        ctx.fillStyle = col;
        ctx.fillRect(ox + i * px, oy + j * px, px, px);
      }
    }
  }

  // Exact softened grass tile variants from src/meadow_art.zig
  function bakeGrassAtlas(grassImg) {
    const { canvas, ctx } = makeOffscreen(256, 32);
    for (let i = 0; i < 8; i++) {
      const off = i * 32;
      ctx.drawImage(grassImg, off, 0);
    }
    try {
      const imgData = ctx.getImageData(0, 0, 256, 32);
      const d = imgData.data;
      for (let i = 0; i < 8; i++) {
        const off = i * 32;
        for (let y = 0; y < 16; y++) {
          for (let x = 0; x < 32; x++) {
            const idx = (y * 256 + (off + x)) * 4;
            const g = d[idx + 1];
            const a = d[idx + 3];
            if (a > 0 && g < 100 && Math.abs(2 * x - 31) + 2 * Math.abs(2 * y - 16) <= 35) {
              d[idx] = 95;
              d[idx + 1] = 160;
              d[idx + 2] = 126;
            }
          }
        }
      }
      ctx.putImageData(imgData, 0, 0);
    } catch (_) {
      // Fallback gracefully if opened directly over file:// without HTTP
    }
    // Add authentic tufts, pebbles, clovers (exact coordinates from src/meadow_art.zig)
    stampRows(ctx, 1 * 32 + 8,  6, ['.l..l', 'lg.g.', ' .gg.'], MEADOW_PALETTE);
    stampRows(ctx, 5 * 32 + 18, 6, ['.l..l', 'lg.g.', ' .gg.'], MEADOW_PALETTE);
    stampRows(ctx, 2 * 32 + 19, 7, ['.ww..', 'wpp.p', '.dd.d'], MEADOW_PALETTE);
    stampRows(ctx, 3 * 32 + 11, 5, ['.lg..', 'lg.gl', '.ggg.', '..d..'], MEADOW_PALETTE);
    stampRows(ctx, 6 * 32 + 17, 5, ['.lg..', 'lg.gl', '.ggg.', '..d..'], MEADOW_PALETTE);
    stampRows(ctx, 4 * 32 + 12, 9, ['l..l.g', '.gg.g.'], MEADOW_PALETTE);
    return canvas;
  }

  function tileIndex(i, j) {
    let key = (Math.imul(i, 0x9e3779b1) + Math.imul(j, 0x85ebca77)) >>> 0;
    key ^= key >>> 13;
    return key & 7;
  }

  // Exact upgraded Royal Beehive (48x48) from src/meadow_art.zig
  function bakeRoyalHive(beehiveImg, opts = {}) {
    const { storage = true, mill = true, loft = true, lab = true, royal = true } = opts;
    const { canvas, ctx } = makeOffscreen(48, 48);
    if (mill) {
      stampRows(ctx, 5, 15, [
        '....bbb....', '...bhhyb...', '..bhyyaab..', '.bhyaaaoab.', 'bhyaaooooab', 'bbbbbbbbbbb',
        '.bhyybyyab.', '.bhyybyyab.', '.bayaayaab.', '.babbbbabb.', '.babwwbaab.', '.babyybaab.',
        '.babbbbaab.', '.baaaaaaab.', 'bhhhhhhyyab', 'baaooooooab', 'bbbbbbbbbbb', '.baaaaaaab.',
        '.baaaaaaab.', '.baaaaaaab.', '.baaaaaaab.', 'bhhhhhyyyab', 'bbbbbbbbbbb',
      ], MEADOW_PALETTE);
    }
    if (lab) {
      stampRows(ctx, 31, 10, [
        '......b......', '.....bwb.....', '.....btb.....', '......b......', '....bbbbb....', '...bhhyyab...',
        '...bbbbbbb...', '...bwtvvvb...', '...bwtuvvb...', '..bwwtuuvvb..', '.bwtttuuuvvb.', 'bwttttttttvvb',
        'bwtwttvvttvvb', 'btttttvvttvvb', 'bvtttttttvvub', 'buvvvvvvvvuub', '.buuuuuuuuub.', '..bbbbbbbbb..',
        '.bhhhyyyyyaab', '.bbbbbbbbbbb.', '..bvvvvvvvb..', '..buwubuwub..', '..butubutub..', '..buuuuuuub..',
        '..buuuuuuub..', '..buuuuuuub..', '.bhhhyyyyyaab', '.bbbbbbbbbbb.',
      ], MEADOW_PALETTE);
    }
    ctx.drawImage(beehiveImg, 8, 16, 32, 32);
    if (storage) {
      for (const dx of [2, 33]) {
        if (loft) {
          stampRows(ctx, dx + 1, 26, [
            '....bbb....', '..bbhhhab..', '.bhhyyyyaab', 'bbbbbbbbbbb', 'bayaayaayab', 'bayyyyyyyab', 'bbbbbbbbbbb',
          ], MEADOW_PALETTE);
        }
        stampRows(ctx, dx, 32, [
          '..bbbbbbbbb..', '.bhhhhhyyyab.', 'bhyyyyyyaaaab', 'bbbbbbbbbbbbb',
          '.bahbbbbbaab.', '.bahbyhybaab.', '.bahbyyybaab.', '.bahbbbbbaab.',
          '.baaooooooob.', 'bhyyyyyyyyyab', 'bbbbbbbbbbbbb',
        ], MEADOW_PALETTE);
      }
    }
    if (royal) {
      stampRows(ctx, 14, 16, [
        '......bbbbbbbb......',
        '....bbhyyyyyyybb....',
        '..bbhyyyyyyyyyaabb..',
        '.bhyyyyyyyyyyyyyaab.',
        'bhhhhhhhhhhhhhyyyyab',
        'baaaaaaaaaaaaaaaaaab',
        'bbbbbbbbbbbbbbbbbbbb',
      ], MEADOW_PALETTE);
      stampRows(ctx, 17, 10, [
        '......bb......',
        '.....bhhb.....',
        'bb...byyb...bb',
        'bhb.bhyyhb.bhb',
        'byhbhyyyyhbhyb',
        'bayyyybbyyyyab',
        '.bayybttbyyab.',
        '.bhyybttbyyab.',
        '.bhhhhyyhhhab.',
        '.baaaaaaaaaab.',
      ], MEADOW_PALETTE);
    }
    if (mill) {
      // Static crisp sails centered on the windmill hub (10, 22)
      stampRows(ctx, 2, 13, [
        '.......bbb.......', '.......bhb.......', '.......bhb.......', '.......bhb.......',
        '.......byb.......', '.......byb.......', '.......bab.......', 'bbbbbbbbbbbbbbbbb',
        'bhhhhyybybyyhhhhb', 'bbbbbbbbbbbbbbbbb', '.......bab.......', '.......byb.......',
        '.......byb.......', '.......bhb.......', '.......bhb.......', '.......bhb.......',
        '.......bbb.......',
      ], MEADOW_PALETTE);
    }
    return canvas;
  }

  // Tint a bee sprite by a Catppuccin color (preserving alpha + crisp pixels)
  function bakeTintedSprite(img, hexColor) {
    const { canvas, ctx } = makeOffscreen(img.width, img.height);
    ctx.drawImage(img, 0, 0);
    try {
      const data = ctx.getImageData(0, 0, img.width, img.height);
      const d = data.data;
      const tr = parseInt(hexColor.slice(1, 3), 16) / 255;
      const tg = parseInt(hexColor.slice(3, 5), 16) / 255;
      const tb = parseInt(hexColor.slice(5, 7), 16) / 255;
      for (let k = 0; k < d.length; k += 4) {
        if (d[k + 3] === 0) continue;
        d[k]     = Math.round(d[k]     * tr);
        d[k + 1] = Math.round(d[k + 1] * tg);
        d[k + 2] = Math.round(d[k + 2] * tb);
      }
      ctx.putImageData(data, 0, 0);
    } catch (_) {
      ctx.globalCompositeOperation = 'source-atop';
      ctx.fillStyle = hexColor;
      ctx.globalAlpha = 0.45;
      ctx.fillRect(0, 0, img.width, img.height);
    }
    return canvas;
  }

  // Exact Bea Buzz 18x18 pixel portrait from src/ui/reporters.zig
  function bakeBeaBuzz() {
    const { canvas, ctx } = makeOffscreen(18, 18);
    const pal = {
      '#': C.crust,
      y: C.yellow,
      o: C.peach,
      p: C.flamingo,
      a: C.pink, // Bea's pink bow accent
      w: C.text,
      b: C.blue,
      s: C.maroon,
      E: C.crust,
      e: C.crust,
      M: C.crust,
    };
    stampRows(ctx, 0, 0, [
      '...##........##...',
      '...##........##...',
      '.....#......#.....',
      '....##########....',
      '...##yyyyyyyy##...',
      '..##yywwyyyyyy##..',
      '..#yyyyyyyyyyyy#..',
      '.##yyyyyyyyyyyy##.',
      '.#yyyEEyyyyEEyyy#.',
      '.#yyyeeyyyyeeyyy#.',
      '.#yooppyMMyppooy#.',
      '..#oyyyyyyyyyyo#..',
      '...##oooooooo##...',
      '..ww.########.ww..',
      '.wbb##aawwaa##bbw.',
      '.ww##yyaaaayy##ww.',
      '...############...',
      '...#oyyyyyyyyo#...',
    ], pal);
    // Pink bow
    stampRows(ctx, 0, 0, [
      '..........##...##.',
      '.........#aa#.#aa#',
      '.........#waa#aaw#',
      '.........#aasssaa#',
      '..........##...##.',
    ], pal);
    // Reporter headset & mic
    ctx.fillStyle = C.mauve;
    ctx.fillRect(0, 7, 2, 4);
    ctx.fillStyle = C.crust;
    ctx.fillRect(1, 11, 5, 1);
    ctx.fillRect(5, 10, 2, 2);
    return canvas;
  }

  // Crisp pixel-art folded "Daily Buzz" newspaper (16x13, warm Picnic paper, zero text)
  function bakeNewspaper() {
    const { canvas, ctx } = makeOffscreen(16, 13);
    const pal = {
      k: '#2b2138', // dark ink outline
      p: '#faf0da', // picnic cream paper
      s: '#e2cfa8', // folded shadow crease
      h: '#f6b93b', // honey masthead bar
      i: '#54412c', // ink column bars
      b: '#89b4fa', // tiny photo accent
    };
    stampRows(ctx, 0, 0, [
      '....kkkkkkkkkk..',
      '...kppppppppppk.',
      '..kpphhhhhhhppk.',
      '..kpppppppppppk.',
      '.kppbbppiiiippk.',
      '.kppbbppiiiipsk.',
      '.kpppppppppppsk.',
      'kppiiiiipiiipsk.',
      'kpppppppppppssk.',
      'kppiiiipiiiissk.',
      'kppppppppppssk..',
      '.kkkkkkkkkkkk...',
      '................',
    ], pal);
    return canvas;
  }

  // Exact Meadow Guests 16x16 pixel art from src/guest_art.zig
  const GUEST_PAL = {
    k: '#2b2138', r: '#e8596a', R: '#b83c56', g: '#7cc46b', G: '#4f9857',
    b: '#9a6a4a', B: '#6d4638', t: '#f0cf9f', w: '#fbf4e8', s: '#d3c8d6',
    S: '#6f6582', o: '#f29a55', O: '#c56a3f', p: '#f4a3b5', y: '#ffd479',
    h: '#ffb0bc',
  };

  const GUEST_ART = {
    ladybug: [
      '...........k..k.', '.....kkkkk..kk..', '...kkrrkrrkkkkk.', '..krhrrkrrrkkkkk',
      '.krhrkrkrkrrkkwk', '.krrrrrkrrrrkkkk', '.krkrrrkrrkrkkk.', '.kRrrkrkrrrRkk..',
      '..kRRRRkRRRkk...', '...kkkkkkkkk....', '...k...k...k....',
    ],
    hedgehog: [
      '....k..k.k......', '..kkbkkbkbk.....', '.kbkbBbBbBbk....', '..kBbBbBbBbbk...',
      '.kbBbBbBbBbttk..', 'kbBbBbBbBbttttk.', '.kBbBbBbBtttktk.', 'kbBbBbBbBttttttk',
      '.kBbBbBbtttttkk.', '.kbBbBbttttttk..', '..kttttttttkk...', '...kkkkkkkk.....',
      '...kk...kk......',
    ],
    bunny: [
      '........kk.kk...', '.......kwpkwpk..', '.......kwpkwpk..', '.......kwpkwpk..',
      '.......kwwkwwk..', '......kwwwwwwwk.', '......kwwwwkwwwk', '..kkkkkwwwwwwwpk',
      '.kwwwwwwwwwpwwk.', 'kwwwwwwwwwwwkk..', 'kwwwwwwwwwwk....', 'kwswwwwwswwk....',
      '.kswwwkkswwk....', '..kkkk..kkk.....',
    ],
    fox: [
      '.........k...k..', '........kok.kok.', '........kookook.', '.kk.....kooooooo',
      'kwwk....kookooko', 'kwwok...kwooooow', 'koook...kwwwkwwk', 'kooook.kkkwwwkk.',
      '.koookkoooookk..', '.kOoooooooowk...', '..kOoooooowwk...', '...kkoOookook...',
      '....kBk..kBk....', '....kk...kk.....',
    ],
    robin: [
      '........kkkk....', '.......kSSSSk...', '......kSSSkSSk..', '......kSSrrrkoo.',
      '..kkkkSSrrrrkk..', '.kSSSSSrrrrrrk..', 'kSSkSSSrrrrrrk..', 'kkkSkSSSrrrrk...',
      '...kSkkkwwwwk...', '....kSSSwwkk....', '.....kkkkk......', '......O..O......',
      '......OO.OO.....',
    ],
    snail: [
      '............k.k.', '....kkkkk...k.k.', '...koooook..ktk.', '..kooOOOook.kttk',
      '.kooOoooOookktkk', '.koOooOooOoktttt', '.koOoOOooOoktttk', '.kooOooooOoktpk.',
      '..kooOOOOokttk..', '.kkkkoooookttk..', 'kttttkkkkkttttk.', 'ktttttttttttttk.',
      '.kkkkkkkkkkkkk..',
    ],
  };

  const HEART_ART = [
    '.kk.kk.', 'krrkrrk', 'krhrrrk', 'krrrrrk', '.krrrk.', '..krk..', '...k...',
  ];

  function bakeGuest(kind) {
    const rows = GUEST_ART[kind];
    const { canvas, ctx } = makeOffscreen(16, 16);
    stampRows(ctx, 0, 16 - rows.length, rows, GUEST_PAL);
    return canvas;
  }

  function bakeHeart() {
    const { canvas, ctx } = makeOffscreen(7, 7);
    stampRows(ctx, 0, 0, HEART_ART, GUEST_PAL);
    return canvas;
  }

  // Pixel-crisp Catppuccin butterfly (15x11 native pixels, matching src/season_art.zig)
  function bakeButterfly(mainColor, accentColor) {
    const { canvas, ctx } = makeOffscreen(15, 11);
    const pal = {
      k: C.mantle,
      c: mainColor,
      a: accentColor,
      w: '#ffffff',
    };
    stampRows(ctx, 0, 0, [
      '....k.....k....',
      '.kkk.k...k.kkk.',
      'kccck.k.k.kccck',
      'kcwcck.k.kccwck',
      'kccccckkkccccck',
      '.kcccckkkcccck.',
      '..kccckkkccck..',
      '.kaaak.k.kaaak.',
      '.kaaak.k.kaaak.',
      '..kkk..k..kkk..',
      '.......k.......',
    ], pal);
    return canvas;
  }

  // ---- Asset loader --------------------------------------------------------

  const SPRITE_NAMES = [
    'grass-cube', 'beehive', 'bee', 'crown', 'royal_jelly',
    'rose', 'tulip', 'dandelion', 'pink_tulip', 'poppy', 'hyacinth', 'red_tulip', 'iris',
  ];

  function loadImage(src) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => resolve(img);
      img.onerror = (e) => reject(new Error(`Failed to load ${src}: ${e}`));
      img.src = src;
    });
  }

  function buildSpritesFromMap(raw) {
    const grassAtlas = bakeGrassAtlas(raw['grass-cube']);
    const royalHive = bakeRoyalHive(raw.beehive);
    const bees = {
      worker: raw.bee,
      swift: bakeTintedSprite(raw.bee, C.blue),
      efficient: bakeTintedSprite(raw.bee, C.green),
      gardener: bakeTintedSprite(raw.bee, C.pink),
    };
    const guests = {};
    for (const k of Object.keys(GUEST_ART)) guests[k] = bakeGuest(k);
    const butterflies = [
      bakeButterfly(C.peach, C.pink),
      bakeButterfly(C.mauve, C.lavender),
      bakeButterfly(C.sky, C.blue),
      bakeButterfly(C.pink, C.mauve),
    ];
    return {
      raw,
      grassAtlas,
      royalHive,
      bees,
      guests,
      heart: bakeHeart(),
      bea: bakeBeaBuzz(),
      newspaper: bakeNewspaper(),
      butterflies,
    };
  }

  function loadFromDOMSync() {
    const domImgs = document.querySelectorAll('img[data-sprite]');
    if (domImgs.length < SPRITE_NAMES.length) return null;
    const raw = {};
    for (const el of domImgs) {
      if (!el.complete || el.naturalWidth === 0) return null;
      raw[el.dataset.sprite] = el;
    }
    return buildSpritesFromMap(raw);
  }

  async function loadAllSprites(spriteBase = '../../../sprites') {
    const sync = loadFromDOMSync();
    if (sync) return sync;
    const entries = await Promise.all(
      SPRITE_NAMES.map(async (name) => [name, await loadImage(`${spriteBase}/${name}.png`)])
    );
    return buildSpritesFromMap(Object.fromEntries(entries));
  }

  function renderWhenReady(canvasId, cfg) {
    const go = () => {
      const canvas = document.getElementById(canvasId);
      const sync = loadFromDOMSync();
      if (sync) {
        drawScene(canvas, sync, cfg);
        document.documentElement.dataset.ready = '1';
      } else {
        loadAllSprites().then((sprites) => {
          drawScene(canvas, sprites, cfg);
          document.documentElement.dataset.ready = '1';
        });
      }
    };
    if (document.readyState === 'complete') go();
    else window.addEventListener('load', go);
  }

  // ---- Sky renderer (exact sunset palette from src/sky.zig) ----------------

  function drawSunsetSky(ctx, w, h, opts = {}) {
    const horizonY = h * (opts.horizonRatio ?? 0.58);
    const topCol   = opts.topColor ?? '#4d3c74';
    const midCol   = opts.midColor ?? '#8e5478';
    const horCol   = opts.horizonColor ?? '#f28b63';
    const botCol   = opts.bottomColor ?? '#76465c';

    // Upper sky -> warm coral horizon
    const gTop = ctx.createLinearGradient(0, 0, 0, horizonY);
    gTop.addColorStop(0.0, topCol);
    gTop.addColorStop(0.54, midCol);
    gTop.addColorStop(1.0, horCol);
    ctx.fillStyle = gTop;
    ctx.fillRect(0, 0, w, Math.ceil(horizonY) + 1);

    // Lower band below horizon (exact src/sky.zig lower darkening)
    const gBot = ctx.createLinearGradient(0, horizonY, 0, h);
    gBot.addColorStop(0.0, horCol);
    gBot.addColorStop(0.65, botCol);
    gBot.addColorStop(1.0, '#4c304b');
    ctx.fillStyle = gBot;
    ctx.fillRect(0, Math.floor(horizonY), w, h - Math.floor(horizonY));

    // Subtle twilight stars in upper sky
    const rand = rng(opts.starSeed ?? 4205);
    const starCount = opts.starCount ?? Math.round((w * h) / 7000);
    for (let i = 0; i < starCount; i++) {
      const sx = rand() * w;
      const sy = rand() * h * 0.46;
      const sz = rand() < 0.7 ? 2 : 3;
      const alpha = (1 - sy / (h * 0.48)) * (0.25 + rand() * 0.55);
      ctx.fillStyle = `rgba(245, 240, 255, ${alpha.toFixed(3)})`;
      ctx.fillRect(Math.round(sx), Math.round(sy), sz, sz);
    }

    // Setting sun glow behind the meadow horizon
    if (opts.sun !== false) {
      const sunX = w * (opts.sunX ?? 0.78);
      const sunY = h * (opts.sunY ?? 0.42);
      const sunR = Math.min(w, h) * (opts.sunR ?? 0.34);
      const sg = ctx.createRadialGradient(sunX, sunY, sunR * 0.04, sunX, sunY, sunR);
      sg.addColorStop(0.0, 'rgba(255, 244, 210, 0.72)');
      sg.addColorStop(0.18, 'rgba(255, 224, 158, 0.42)');
      sg.addColorStop(0.55, 'rgba(250, 168, 114, 0.16)');
      sg.addColorStop(1.0, 'rgba(250, 168, 114, 0.0)');
      ctx.fillStyle = sg;
      ctx.fillRect(sunX - sunR, sunY - sunR, sunR * 2, sunR * 2);

      // Soft layered sun core (no harsh hard-edged circle)
      const coreR = Math.max(16, Math.round(sunR * 0.14));
      const cg = ctx.createRadialGradient(sunX, sunY, coreR * 0.35, sunX, sunY, coreR * 1.45);
      cg.addColorStop(0.0, 'rgba(255, 248, 224, 0.92)');
      cg.addColorStop(0.68, 'rgba(255, 240, 198, 0.80)');
      cg.addColorStop(1.0, 'rgba(255, 224, 165, 0.0)');
      ctx.fillStyle = cg;
      ctx.beginPath();
      ctx.arc(sunX, sunY, coreR * 1.45, 0, Math.PI * 2);
      ctx.fill();
    }

    // Soft unified clouds (rendered opaque onto a buffer, then stamped once to avoid harsh oval overlap seams)
    const clouds = opts.clouds ?? [
      { x: 0.14, y: 0.16, s: 1.0, a: 0.24 },
      { x: 0.34, y: 0.11, s: 0.72, a: 0.18 },
      { x: 0.74, y: 0.14, s: 1.15, a: 0.25 },
      { x: 0.89, y: 0.24, s: 0.82, a: 0.20 },
    ];
    const cloudUnit = Math.max(0.55, Math.min(w, h) / 480);
    for (const cl of clouds) {
      const cx = cl.x * w;
      const cy = cl.y * h;
      const s = cl.s * cloudUnit;
      const cw = Math.ceil(190 * s);
      const ch = Math.ceil(96 * s);
      const buf = makeOffscreen(cw, ch);
      const bctx = buf.ctx;
      const ox = cw * 0.5;
      const oy = ch * 0.56;
      // Soft rose-cream cloud silhouette
      const puffs = [
        [0, 0, 46, 20],
        [-34, 8, 32, 16],
        [36, 9, 30, 15],
        [6, -10, 30, 17],
        [-16, -6, 26, 15],
      ];
      const cg = bctx.createLinearGradient(0, oy - 28 * s, 0, oy + 24 * s);
      cg.addColorStop(0, '#fff0e6');
      cg.addColorStop(1, '#f4b59e');
      bctx.fillStyle = cg;
      for (const [dx, dy, rx, ry] of puffs) {
        bctx.beginPath();
        bctx.ellipse(ox + dx * s, oy + dy * s, rx * s, ry * s, 0, 0, Math.PI * 2);
        bctx.fill();
      }
      ctx.save();
      ctx.globalAlpha = cl.a;
      ctx.drawImage(buf.canvas, Math.round(cx - ox), Math.round(cy - oy));
      ctx.restore();
    }
  }

  // ---- Village cottages & Bee TV studio (rear edge, from src/season_art.zig) -

  function drawVillage(ctx, sprites, gridW, offsetX, offsetY, scale, opts = {}) {
    if (opts.village === false) return;
    const s = scale / 2;
    const mid = Math.floor(gridW / 2);

    // 3 cozy neighborhood cottages along j = -1
    const cottageCount = opts.cottages ?? 3;
    for (let k = 0; k < cottageCount; k++) {
      const ci = mid - 1 + k;
      const pos = isoToXY(ci, -1, offsetX, offsetY, scale);
      ctx.drawImage(sprites.grassAtlas, tileIndex(ci + 11, 2) * 32, 0, 32, 32, pos.x, pos.y, 32 * scale, 32 * scale);
      const lx = pos.x + 16 * scale;
      const ly = pos.y + 8 * scale;
      const x = Math.round(lx - 5.5 * s);
      const y = Math.round(ly - 10 * s);
      const roofCol = k % 2 === 0 ? C.maroon : C.mauve;
      // Outline + cottage wall
      ctx.fillStyle = C.crust;
      ctx.fillRect(x - s, y - s, Math.round(13 * s), Math.round(12 * s));
      ctx.fillStyle = C.peach;
      ctx.fillRect(x, y, Math.round(11 * s), Math.round(10 * s));
      // Warm lit window/door
      ctx.fillStyle = C.mantle;
      ctx.fillRect(Math.round(x + 4 * s), Math.round(y + 3 * s), Math.round(4 * s), Math.round(7 * s));
      ctx.fillStyle = C.yellow;
      ctx.fillRect(Math.round(x + 5 * s), Math.round(y + 4 * s), Math.round(2 * s), Math.round(2 * s));
      // Roof triangle
      ctx.fillStyle = roofCol;
      ctx.beginPath();
      ctx.moveTo(x + 5.5 * s, y - 8 * s);
      ctx.lineTo(x - 2 * s, y + s);
      ctx.lineTo(x + 13 * s, y + s);
      ctx.closePath();
      ctx.fill();
    }

    // Bee TV broadcast studio along i = -1
    if (opts.studio !== false) {
      const pos = isoToXY(-1, mid, offsetX, offsetY, scale);
      ctx.drawImage(sprites.grassAtlas, tileIndex(5, mid + 9) * 32, 0, 32, 32, pos.x, pos.y, 32 * scale, 32 * scale);
      const lx = pos.x + 16 * scale;
      const ly = pos.y + 8 * scale;
      const x = Math.round(lx - 11.5 * s);
      const topY = Math.round(ly - 23 * s);
      const h = Math.round(ly - topY);
      ctx.fillStyle = C.crust;
      ctx.fillRect(x - s, topY - s, Math.round(25 * s), h + Math.round(2 * s));
      ctx.fillStyle = C.surface1;
      ctx.fillRect(x, topY, Math.round(23 * s), h);
      ctx.fillStyle = C.sky;
      ctx.fillRect(Math.round(x + 2 * s), Math.round(topY + 2 * s), Math.round(19 * s), Math.round(10 * s));
      ctx.fillStyle = C.mantle;
      ctx.fillRect(Math.round(x + 5 * s), Math.round(topY + 4 * s), Math.round(13 * s), Math.round(6 * s));
      // Antenna + red on-air beacon
      ctx.fillStyle = C.crust;
      ctx.fillRect(Math.round(x + 11 * s), Math.round(topY - 11 * s), Math.max(2, Math.round(2 * s)), Math.round(11 * s));
      ctx.fillStyle = C.red;
      ctx.fillRect(Math.round(x + 10 * s), Math.round(topY - 13 * s), Math.round(4 * s), Math.round(4 * s));
      ctx.fillStyle = C.yellow;
      ctx.fillRect(Math.round(x + 10 * s), Math.round(topY + 6 * s), Math.round(3 * s), Math.round(3 * s));
    }
  }

  // ---- Main isometric meadow + flowers + hive + guests + Bea + bees --------

  const ALL_FLOWERS = [
    'rose', 'tulip', 'dandelion', 'pink_tulip',
    'poppy', 'hyacinth', 'red_tulip', 'iris',
  ];

  function drawScene(canvas, sprites, cfg) {
    const w = canvas.width;
    const h = canvas.height;
    const ctx = canvas.getContext('2d');
    ctx.imageSmoothingEnabled = false;

    // 1. Sunset sky
    drawSunsetSky(ctx, w, h, cfg.sky || {});

    const gridW = cfg.gridW ?? 15;
    const gridH = cfg.gridH ?? 15;
    const scale = cfg.scale ?? 2; // STRICT INTEGER!
    const offsetX = Math.round(cfg.offsetX ?? w * 0.5);
    const offsetY = Math.round(cfg.offsetY ?? h * 0.14);

    // Subtle soft warm atmospheric drop-shadow under the floating island
    const bottomCorner = isoToXY(gridW - 1, gridH - 1, offsetX, offsetY, scale);
    const topCorner = isoToXY(0, 0, offsetX, offsetY, scale);
    const islandMidX = offsetX;
    const islandMidY = (topCorner.y + bottomCorner.y) * 0.5 + 16 * scale;
    const islandSpanX = (gridW + gridH) * 16 * scale * 0.55;
    const islandSpanY = (gridW + gridH) * 8 * scale * 0.55;
    ctx.save();
    ctx.fillStyle = 'rgba(20, 12, 34, 0.24)';
    ctx.beginPath();
    ctx.ellipse(islandMidX, islandMidY + 18 * scale, islandSpanX * 0.72, islandSpanY * 0.64, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // 2. Village cottages & Bee TV studio behind the meadow
    drawVillage(ctx, sprites, gridW, offsetX, offsetY, scale, cfg.villageOpts || {});

    // 3. Isometric grass diamond (painter's order: increasing i + j)
    for (let sum = 0; sum <= gridW + gridH - 2; sum++) {
      for (let i = 0; i < gridW; i++) {
        const j = sum - i;
        if (j < 0 || j >= gridH) continue;
        const pos = isoToXY(i, j, offsetX, offsetY, scale);
        const variant = tileIndex(i, j);
        ctx.drawImage(sprites.grassAtlas, variant * 32, 0, 32, 32, pos.x, pos.y, 32 * scale, 32 * scale);
      }
    }

    // Reserve tiles for hive, guests, Bea Buzz, newspaper, and foreground clearance
    // (flowers rise upward, so reserving (i+1,j), (i,j+1), (i+1,j+1) keeps every character unobstructed!)
    const hiveI = cfg.hive?.i ?? Math.floor(gridW / 2);
    const hiveJ = cfg.hive?.j ?? Math.floor(gridH / 2);
    const reserved = new Set();
    const reserve = (ri, rj, rad = 0) => {
      for (let di = -rad; di <= rad; di++) {
        for (let dj = -rad; dj <= rad; dj++) reserved.add(`${ri + di},${rj + dj}`);
      }
    };
    const reserveFront = (ri, rj) => {
      reserved.add(`${ri},${rj}`);
      reserved.add(`${ri + 1},${rj}`);
      reserved.add(`${ri},${rj + 1}`);
      reserved.add(`${ri + 1},${rj + 1}`);
    };
    if (cfg.hive !== false) {
      reserve(hiveI, hiveJ, 1);
      reserved.add(`${hiveI + 2},${hiveJ + 1}`);
      reserved.add(`${hiveI + 1},${hiveJ + 2}`);
      reserved.add(`${hiveI + 2},${hiveJ + 2}`);
    }
    for (const g of cfg.guests || []) reserveFront(g.i, g.j);
    if (cfg.bea) reserveFront(cfg.bea.i, cfg.bea.j);
    if (cfg.newspaper) reserveFront(cfg.newspaper.i, cfg.newspaper.j);

    // Deterministic clustered flower placement covering all 8 Mocha species
    const flowerMap = new Map();
    const rand = rng(cfg.flowerSeed ?? 9050);
    const density = cfg.flowerDensity ?? 0.56;

    // Seed explicit vibrant patches so all 8 flower colors are richly represented
    const patchCenters = [];
    for (let idx = 0; idx < ALL_FLOWERS.length * 2; idx++) {
      patchCenters.push({
        flower: ALL_FLOWERS[idx % ALL_FLOWERS.length],
        i: 1 + rand() * (gridW - 2),
        j: 1 + rand() * (gridH - 2),
      });
    }

    for (let i = 0; i < gridW; i++) {
      for (let j = 0; j < gridH; j++) {
        const key = `${i},${j}`;
        if (reserved.has(key)) continue;
        if (cfg.clearZone && cfg.clearZone(i, j)) continue;
        if (rand() > density) continue;

        // Pick closest patch center (with occasional wildflower mix) for natural beds
        let best = patchCenters[0];
        let bestDist = Infinity;
        for (const p of patchCenters) {
          const d = (p.i - i) * (p.i - i) + (p.j - j) * (p.j - j);
          if (d < bestDist) {
            bestDist = d;
            best = p;
          }
        }
        const flower = rand() < 0.78 ? best.flower : ALL_FLOWERS[Math.floor(rand() * ALL_FLOWERS.length)];
        // Mostly mature bloom (frame 4), with 14% budding (frame 3) for organic depth
        const frame = rand() < 0.86 ? 4 : 3;
        flowerMap.set(key, { flower, frame });
      }
    }

    // Apply any explicit hero flowers specified by the template (skipping reserved character buffers)
    for (const hf of cfg.heroFlowers || []) {
      const k = `${hf.i},${hf.j}`;
      if (reserved.has(k)) continue;
      flowerMap.set(k, { flower: hf.flower, frame: hf.frame ?? 4, golden: !!hf.golden });
    }

    // Build lookup maps for guests, Bea, newspaper
    const guestAt = new Map();
    for (const g of cfg.guests || []) guestAt.set(`${g.i},${g.j}`, g);

    // 4. Depth-sorted objects on meadow (flowers, Royal Hive, Meadow Guests, Bea + newspaper)
    for (let sum = 0; sum <= gridW + gridH - 2; sum++) {
      for (let i = 0; i < gridW; i++) {
        const j = sum - i;
        if (j < 0 || j >= gridH) continue;
        const key = `${i},${j}`;
        const pos = isoToXY(i, j, offsetX, offsetY, scale);
        const cx = pos.x + 16 * scale;
        const cy = pos.y + 8 * scale;

        // Flower
        const fl = flowerMap.get(key);
        if (fl) {
          // Soft ground shadow
          ctx.fillStyle = 'rgba(17, 17, 27, 0.22)';
          ctx.beginPath();
          ctx.ellipse(cx, cy + 2 * scale, 6 * scale, 2.6 * scale, 0, 0, Math.PI * 2);
          ctx.fill();

          if (fl.golden) {
            // Subtle golden glow halo for rare golden bloom!
            const gg = ctx.createRadialGradient(cx, cy - 8 * scale, 2 * scale, cx, cy - 8 * scale, 16 * scale);
            gg.addColorStop(0, 'rgba(255, 232, 130, 0.55)');
            gg.addColorStop(1, 'rgba(255, 232, 130, 0)');
            ctx.fillStyle = gg;
            ctx.fillRect(cx - 16 * scale, cy - 24 * scale, 32 * scale, 32 * scale);
          }

          const img = sprites.raw[fl.flower];
          const fx = Math.round(cx - 16 * scale);
          const fy = Math.round(cy - 24 * scale);
          ctx.drawImage(img, fl.frame * 32, 0, 32, 32, fx, fy, 32 * scale, 32 * scale);
        }

        // Upgraded Royal Beehive
        if (cfg.hive !== false && i === hiveI && j === hiveJ) {
          const hScale = cfg.hive?.scale ?? scale; // integer!
          const hw = 48 * hScale;
          const hh = 48 * hScale;
          // Warm ground shadow beneath the hive complex
          ctx.fillStyle = 'rgba(17, 17, 27, 0.30)';
          ctx.beginPath();
          ctx.ellipse(cx, cy + 3 * hScale, 20 * hScale, 8 * hScale, 0, 0, Math.PI * 2);
          ctx.fill();
          // Soft warm honey aura behind the royal crown
          const aura = ctx.createRadialGradient(cx, cy - 16 * hScale, 2 * hScale, cx, cy - 16 * hScale, 28 * hScale);
          aura.addColorStop(0, 'rgba(255, 224, 132, 0.35)');
          aura.addColorStop(1, 'rgba(255, 224, 132, 0)');
          ctx.fillStyle = aura;
          ctx.fillRect(cx - 28 * hScale, cy - 44 * hScale, 56 * hScale, 56 * hScale);

          ctx.drawImage(
            sprites.royalHive,
            0, 0, 48, 48,
            Math.round(cx - hw / 2),
            Math.round(cy - hh + 8 * hScale),
            hw, hh
          );
        }

        // Meadow Guests (Maple the fox, Clover the bunny, Dot the ladybug, Pins the hedgehog...)
        const g = guestAt.get(key);
        if (g) {
          const gs = g.scale ?? scale; // integer!
          const sp = sprites.guests[g.kind];
          if (sp) {
            ctx.fillStyle = 'rgba(17, 17, 27, 0.28)';
            ctx.beginPath();
            ctx.ellipse(cx, cy + 2 * gs, 7 * gs, 2.8 * gs, 0, 0, Math.PI * 2);
            ctx.fill();
            ctx.save();
            if (g.flip) {
              ctx.translate(Math.round(cx + 8 * gs), Math.round(cy - 14 * gs));
              ctx.scale(-1, 1);
              ctx.drawImage(sp, 0, 0, 16, 16, 0, 0, 16 * gs, 16 * gs);
            } else {
              ctx.drawImage(sp, 0, 0, 16, 16, Math.round(cx - 8 * gs), Math.round(cy - 14 * gs), 16 * gs, 16 * gs);
            }
            ctx.restore();
            if (g.heart) {
              const hs = Math.max(1, Math.floor(gs * 0.75));
              ctx.drawImage(
                sprites.heart, 0, 0, 7, 7,
                Math.round(cx - (7 * hs) / 2),
                Math.round(cy - 16 * gs - 7 * hs),
                7 * hs, 7 * hs
              );
            }
          }
        }

        // Bea Buzz reporter accent
        if (cfg.bea && i === cfg.bea.i && j === cfg.bea.j) {
          const bs = cfg.bea.scale ?? scale; // integer!
          ctx.fillStyle = 'rgba(17, 17, 27, 0.28)';
          ctx.beginPath();
          ctx.ellipse(cx, cy + 2 * bs, 8 * bs, 3 * bs, 0, 0, Math.PI * 2);
          ctx.fill();
          ctx.drawImage(
            sprites.bea, 0, 0, 18, 18,
            Math.round(cx - 9 * bs),
            Math.round(cy - 16 * bs),
            18 * bs, 18 * bs
          );
        }

        // Folded Daily Buzz pixel newspaper accent
        if (cfg.newspaper && i === cfg.newspaper.i && j === cfg.newspaper.j) {
          const ns = cfg.newspaper.scale ?? scale; // integer!
          ctx.fillStyle = 'rgba(17, 17, 27, 0.25)';
          ctx.beginPath();
          ctx.ellipse(cx, cy + 2 * ns, 7 * ns, 2.5 * ns, 0, 0, Math.PI * 2);
          ctx.fill();
          ctx.drawImage(
            sprites.newspaper, 0, 0, 16, 13,
            Math.round(cx - 8 * ns),
            Math.round(cy - 10 * ns),
            16 * ns, 13 * ns
          );
        }
      }
    }

    // 5. Lively bees buzzing over the meadow (all 4 types + golden pollen trails)
    const beeRand = rng(cfg.beeSeed ?? 7711);
    const beeTypes = ['worker', 'worker', 'worker', 'swift', 'efficient', 'gardener'];
    const beeCount = cfg.beeCount ?? 14;
    const beeScale = cfg.beeScale ?? Math.max(1, Math.floor(scale * 0.5)); // integer!
    const customBees = cfg.bees || [];

    // Keep random bees off the faces of the Royal Hive, Bea Buzz, and Meadow Guests
    const beeClear = (bi, bj) => {
      if (cfg.hive !== false && Math.hypot(bi - hiveI, bj - hiveJ) < 1.9) return false;
      if (cfg.bea && Math.hypot(bi - cfg.bea.i, bj - cfg.bea.j) < 1.5) return false;
      if (cfg.newspaper && Math.hypot(bi - cfg.newspaper.i, bj - cfg.newspaper.j) < 1.2) return false;
      for (const g of cfg.guests || []) {
        if (Math.hypot(bi - g.i, bj - g.j) < 1.4) return false;
      }
      return true;
    };

    const allBees = [...customBees];
    let tries = 0;
    while (allBees.length < customBees.length + beeCount && tries < beeCount * 8) {
      tries++;
      const bi = 0.6 + beeRand() * (gridW - 1.2);
      const bj = 0.6 + beeRand() * (gridH - 1.2);
      if (!beeClear(bi, bj)) continue;
      const pos = isoToXY(bi, bj, offsetX, offsetY, scale);
      const idx = allBees.length;
      allBees.push({
        x: pos.x + 16 * scale,
        y: pos.y + 8 * scale - (10 + beeRand() * 14) * scale,
        groundY: pos.y + 8 * scale + 2 * scale,
        type: beeTypes[idx % beeTypes.length],
        scale: beeScale,
        pollen: beeRand() < 0.45,
        flip: beeRand() < 0.5,
      });
    }

    for (const b of allBees) {
      const sp = sprites.bees[b.type || 'worker'];
      const bs = b.scale ?? beeScale;
      // Soft tiny ground shadow
      if (b.groundY != null) {
        ctx.fillStyle = 'rgba(17, 17, 27, 0.22)';
        ctx.beginPath();
        ctx.ellipse(b.x, b.groundY, 4 * bs, 1.8 * bs, 0, 0, Math.PI * 2);
        ctx.fill();
      }
      // Golden pollen glow + trail dots for pollen-laden bees
      if (b.pollen) {
        const pg = ctx.createRadialGradient(b.x, b.y, 1, b.x, b.y, 12 * bs);
        pg.addColorStop(0, 'rgba(255, 232, 120, 0.48)');
        pg.addColorStop(1, 'rgba(255, 232, 120, 0)');
        ctx.fillStyle = pg;
        ctx.fillRect(b.x - 12 * bs, b.y - 12 * bs, 24 * bs, 24 * bs);
        const dir = b.flip ? 1 : -1;
        for (let t = 1; t <= 3; t++) {
          ctx.fillStyle = `rgba(249, 226, 175, ${(0.75 - t * 0.2).toFixed(2)})`;
          ctx.fillRect(Math.round(b.x + dir * t * 7 * bs), Math.round(b.y + t * 2 * bs), Math.max(2, bs * 2), Math.max(2, bs * 2));
        }
      }
      ctx.save();
      const bx = Math.round(b.x - 16 * bs);
      const by = Math.round(b.y - 16 * bs);
      if (b.flip) {
        ctx.translate(bx + 32 * bs, by);
        ctx.scale(-1, 1);
        ctx.drawImage(sp, 0, 0, 32, 32, 0, 0, 32 * bs, 32 * bs);
      } else {
        ctx.drawImage(sp, 0, 0, 32, 32, bx, by, 32 * bs, 32 * bs);
      }
      ctx.restore();
    }

    // 6. Migrating butterflies (crisp integer-scaled pixel butterflies)
    const butterflies = cfg.butterflies || [];
    for (let k = 0; k < butterflies.length; k++) {
      const bf = butterflies[k];
      const sp = sprites.butterflies[bf.color ?? (k % sprites.butterflies.length)];
      const bfs = bf.scale ?? Math.max(1, scale); // integer!
      const bx = Math.round(bf.x * w - (15 * bfs) / 2);
      const by = Math.round(bf.y * h - (11 * bfs) / 2);
      ctx.save();
      ctx.translate(bx + (15 * bfs) / 2, by + (11 * bfs) / 2);
      if (bf.rot) ctx.rotate((bf.rot * Math.PI) / 180);
      ctx.drawImage(sp, 0, 0, 15, 11, Math.round((-15 * bfs) / 2), Math.round((-11 * bfs) / 2), 15 * bfs, 11 * bfs);
      ctx.restore();
    }

    // 7. Subtle seasonal touch: drifting spring petals & glowing warm twilight fireflies
    const pRand = rng(cfg.particleSeed ?? 3141);
    const petalCount = cfg.petalCount ?? 22;
    const petalColors = [C.pink, C.rosewater, C.peach];
    for (let i = 0; i < petalCount; i++) {
      const px = Math.round(pRand() * w);
      const py = Math.round(pRand() * h);
      const ps = Math.max(2, Math.round(scale * (pRand() < 0.6 ? 1.5 : 2.2)));
      ctx.save();
      ctx.translate(px, py);
      ctx.rotate((pRand() - 0.5) * 1.4);
      ctx.fillStyle = petalColors[i % petalColors.length];
      ctx.globalAlpha = 0.55 + pRand() * 0.35;
      ctx.fillRect(-ps, -Math.ceil(ps * 0.45), ps * 2, Math.max(2, Math.round(ps * 0.9)));
      ctx.restore();
    }

    const fireflyCount = cfg.fireflyCount ?? 18;
    for (let i = 0; i < fireflyCount; i++) {
      const fx = Math.round(pRand() * w);
      const fy = Math.round((0.18 + pRand() * 0.78) * h);
      const fr = Math.max(4, scale * (3 + pRand() * 4));
      const fg = ctx.createRadialGradient(fx, fy, 0, fx, fy, fr);
      fg.addColorStop(0, 'rgba(255, 245, 190, 0.9)');
      fg.addColorStop(0.4, 'rgba(249, 226, 175, 0.35)');
      fg.addColorStop(1, 'rgba(249, 226, 175, 0)');
      ctx.fillStyle = fg;
      ctx.fillRect(fx - fr, fy - fr, fr * 2, fr * 2);
    }

    // 8. Unified warm sunset ambient wash + gentle cozy vignette (from src/sky.zig)
    ctx.fillStyle = 'rgba(255, 152, 92, 0.08)';
    ctx.fillRect(0, 0, w, h);

    const vigStrength = cfg.vignette ?? 0.34;
    if (vigStrength > 0) {
      const r = Math.max(w, h) * 0.72;
      const vg = ctx.createRadialGradient(w * 0.5, h * 0.5, r * 0.35, w * 0.5, h * 0.5, r);
      vg.addColorStop(0, 'rgba(17, 17, 27, 0)');
      vg.addColorStop(1, `rgba(17, 17, 27, ${vigStrength})`);
      ctx.fillStyle = vg;
      ctx.fillRect(0, 0, w, h);
    }

    // Optional extra darkening/scrim (e.g. for page_background or library_hero left safe zone)
    if (cfg.afterDraw) cfg.afterDraw(ctx, w, h, sprites);
  }

  return {
    C,
    isoToXY,
    loadAllSprites,
    renderWhenReady,
    drawSunsetSky,
    drawScene,
  };
})();
