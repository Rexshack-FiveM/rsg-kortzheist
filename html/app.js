// The planner's page, the panel, the camera, and the three puzzles: the access code, the laser grid and the fingerprint.
const root = document.getElementById('app')
const side = document.getElementById('panel')
const box = document.getElementById('game')
const S = { labels: {}, data: null, busy: false }

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text
}
const money = n => '$' + Number(n || 0).toLocaleString()
const clamp = v => Math.max(0, Math.min(1, v))

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k === 'class') el.className = v
    else if (k === 'text') el.textContent = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids) if (kid) el.append(kid)
  return el
}

function closeIcon() {
  const ns = 'http://www.w3.org/2000/svg'
  const svg = document.createElementNS(ns, 'svg')
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: 18, height: 18, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'aria-hidden': 'true' })) svg.setAttribute(k, v)
  const path = document.createElementNS(ns, 'path')
  path.setAttribute('d', 'M6 6l12 12M18 6L6 18')
  svg.append(path)
  return svg
}

async function post(name, body = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) })
    return (await res.json()) || {}
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}
const close = () => post('close')

/* ---------------------------------------------------------------- the planner */
function toast(text) {
  root.querySelectorAll('.toast').forEach(e => e.remove())
  const node = h('div', { class: 'toast', text: '✕ ' + text, role: 'alert' })
  root.querySelector('.win')?.append(node)
  setTimeout(() => node.remove(), 3500)
}

async function ask(name, value) {
  if (S.busy) return
  S.busy = true
  const res = await post(name, { value })
  S.busy = false
  if (root.hidden) return
  if (res.ok) { S.data = res; return draw() }
  toast(t(res.err || 'err_generic', res.arg))
}

const row = (done, text, more) => h('div', { class: 'task' + (done ? ' done' : '') }, h('i', { text: done ? '✓' : '○', 'aria-hidden': 'true' }), h('span', { text }), more && h('em', { text: more }))

function crew() {
  const { plan: p, max } = S.data
  return h('section', { class: 'box' },
    h('div', { class: 'top' }, h('b', { text: t('crew', p.crew.length, max) })),
    ...p.crew.map(m => h('div', { class: 'member' },
      h('span', { text: m.name }),
      m.leader && h('span', { class: 'tag', text: '★ ' + t('leader') }),
      p.leader && !m.you && h('button', { class: 'small', text: t('kick'), onclick: () => ask('kick', m.id) }))),
    h('button', { text: t(p.leader ? 'cancel_plan' : 'leave_plan'), onclick: () => ask('quit') }))
}

const WAYS = ['staff', 'sewer', 'bay']
function ways() {
  const { plan: p, ways: list } = S.data
  return h('section', { class: 'box' }, h('b', { class: 'head', text: '1. ' + t('page_ways') }),
    ...WAYS.map(way => {
      const seen = p.scouted[way], chosen = p.way === way
      return h('div', { class: 'way' + (chosen ? ' on' : '') },
        h('div', { class: 'top' }, h('b', { text: t('way_' + way) }), h('span', { class: 'tag' + (list[way].loud ? ' loud' : ''), text: t(list[way].loud ? 'loud' : 'quiet') }), h('span', { class: 'pay', text: money(list[way].cost) })),
        h('p', { text: t('about_' + way) }),
        seen ? p.leader ? h('button', { class: chosen ? '' : 'primary', text: chosen ? '✓ ' + t('chosen') : t('choose'), disabled: chosen, onclick: () => ask('way', way) }) : chosen && row(true, t('chosen'))
          : row(false, t('needs_photo')))
    }))
}

function preps() {
  const p = S.data.plan
  return h('section', { class: 'box' }, h('b', { class: 'head', text: '2. ' + t('page_prep') }),
    row(p.prep.code, t('about_code')), row(p.prep.device, t('about_device')), row(p.prep.cutter, t('about_cutter'), t('optional')),
    h('b', { class: 'head', text: t('page_photos') }),
    ...['box', 'booth', 'poster'].map(n => row(p.scouted[n], t('about_photo_' + n), t('optional'))))
}

function open() {
  const d = S.data
  const stop = d.need ? t('need_level', d.need) : d.wait > 0 ? t('wait_you', d.wait) : null
  return [h('div', { class: 'note', text: t('intro') }),
    d.museum && h('div', { class: 'note', text: d.museum < 0 ? t('err_inside') : t('err_museum', d.museum) }),
    h('button', { class: 'primary', text: stop || (d.full ? t('err_busy') : t('new_plan')), disabled: !!stop || d.full, onclick: () => ask('plan') }),
    d.open.length > 0 && h('section', { class: 'box' }, h('b', { class: 'head', text: t('open_plans') }),
      ...d.open.map(o => h('div', { class: 'member' }, h('span', { text: o.name }), h('span', { class: 'muted', text: o.crew + ' / ' + d.max }),
        h('button', { class: 'small', text: t('join'), disabled: d.wait > 0 || o.crew >= d.max, onclick: () => ask('join', o.id) }))))]
}

function draw() {
  const d = S.data, p = d.plan
  const body = d.busy ? [h('div', { class: 'note', text: t('stage_out') })]
    : p ? [h('div', { class: 'note', text: t(p.way && p.ready ? 'intro_ready' : p.leader ? 'intro_leader' : 'intro_member') }), ways(), preps(), crew(), h('div', { class: 'muted', text: t('plan_left', p.left) })]
      : open()
  const top = root.querySelector('.body')?.scrollTop || 0
  root.replaceChildren(h('div', { class: 'win', role: 'dialog', 'aria-label': t('title') },
    h('header', {}, h('h1', { text: t('title') }), h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: close }, closeIcon())),
    h('div', { class: 'body' }, ...body.filter(Boolean))))
  root.querySelector('.body').scrollTop = top
}

/* ---------------------------------------------------------------- the panel */
function panel(d) {
  side.className = ['right', 'left', 'top-left', 'top'].includes(d.position) ? d.position : 'right'
  side.replaceChildren(h('h2', { text: d.title }), h('div', { class: 'status', text: d.status }),
    ...d.rows.map(([label, value]) => h('div', { class: 'mrow' }, h('span', { text: label }), h('b', { text: value }))))
}

/* ---------------------------------------------------------------- games */
let game = null // { key(code, down), stop() }
function endGame() {
  game?.stop()
  game = null
  box.hidden = true
  box.replaceChildren()
}
const finish = done => post('gameEnd', { done })
const keys = (...list) => h('div', { class: 'keys' }, ...list.map(([k, text]) => h('span', {}, h('kbd', { text: k }), ' ' + t(text))))

// The access code: six digits, typed.
function computer({ code, tries }) {
  box.className = 'code'
  const left = h('b', { text: String(tries) }), state = h('div', { class: 'state', role: 'status', text: t('code_help') })
  const cells = Array.from({ length: 6 }, () => h('div', { class: 'digit' }))
  let typed = '', busy = false, over = false
  box.append(h('h2', { text: t('code_title') }), h('div', { class: 'mrow' }, h('span', { text: t('prep_code') }), h('b', { text: code || '-' })), h('div', { class: 'digits' }, ...cells),
    h('div', { class: 'mrow' }, h('span', { text: t('hack_tries') }), left), state, keys(['0-9', 'code_type'], ['Backspace', 'code_back'], ['Enter', 'hack_check'], ['X', 'stop']))
  const show = () => cells.forEach((c, i) => { c.textContent = typed[i] || ''; c.className = 'digit' + (i === typed.length ? ' at' : '') })
  show()
  async function check() {
    if (typed.length !== 6) return say(state, t('code_six'), true)
    busy = true
    const res = await post('gameTry', { value: typed })
    busy = false
    if (over || !box.childElementCount) return
    if (res.ok) { over = true; return finish(true) }
    typed = ''
    show()
    if (res.err === 'code_wrong') { left.textContent = String(res.tries); return say(state, t('code_wrong'), true) }
    over = true
    say(state, t(res.err || 'err_generic', res.arg), true)
    setTimeout(() => finish(false), 1400)
  }
  return {
    stop: () => { over = true },
    key: (code, down) => {
      if (!down || over || busy) return
      const n = /^(?:Digit|Numpad)([0-9])$/.exec(code)
      if (n) { if (typed.length < 6) typed += n[1] }
      else if (code === 'Backspace') typed = typed.slice(0, -1)
      else if (code === 'Enter' || code === 'NumpadEnter') return check()
      else if (code === 'KeyX' || code === 'Escape') { over = true; return finish(false) }
      show()
    }
  }
}

function countdown(node, seconds, end) {
  const till = performance.now() + seconds * 1000
  const tick = () => {
    const s = Math.max(0, Math.ceil((till - performance.now()) / 1000))
    node.textContent = s + ' s'
    if (s <= 0) end()
  }
  tick()
  return setInterval(tick, 200)
}
const say = (node, text, bad) => { node.textContent = (bad ? '✕ ' : '') + text; node.className = 'state' + (bad ? ' bad' : '') }

// The laser grid: every switch also flips its neighbours. All of them have to be off.
function lasers({ grid, seconds }) {
  box.className = 'grid4'
  const on = Array.from({ length: 16 }, (_, i) => grid[i] === true), start = [...on]
  let at = 0, pressed = [], over = false, busy = false
  const time = h('b'), left = h('b'), state = h('div', { class: 'state', role: 'status', text: t('grid_help') })
  const cells = on.map(() => h('div', { class: 'sw' }))
  box.append(h('h2', { text: t('grid_title') }), h('div', { class: 'board' }, ...cells),
    h('div', { class: 'mrow' }, h('span', { text: t('hack_time') }), time), h('div', { class: 'mrow' }, h('span', { text: t('grid_left') }), left), state,
    keys(['W A S D', 'hack_move'], ['Space', 'grid_flip'], ['R', 'grid_reset'], ['X', 'stop']))
  const show = () => {
    cells.forEach((c, i) => { c.className = 'sw' + (on[i] ? ' on' : '') + (i === at ? ' at' : ''); c.textContent = on[i] ? '|||' : '' })
    left.textContent = String(on.filter(Boolean).length)
  }
  show()
  const timer = countdown(time, seconds, () => { if (!over) { over = true; finish(false) } })
  async function flip() {
    if (pressed.length >= 200) return
    pressed.push(at + 1)
    const x = at % 4, y = Math.floor(at / 4)
    for (const [dx, dy] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const a = x + dx, b = y + dy
      if (a >= 0 && a < 4 && b >= 0 && b < 4) on[b * 4 + a] = !on[b * 4 + a]
    }
    show()
    if (on.some(Boolean)) return
    busy = true
    const res = await post('gameTry', { value: pressed })
    busy = false
    if (over || !box.childElementCount) return
    over = true
    if (res.ok) return finish(true)
    say(state, t(res.err || 'err_generic', res.arg), true)
    setTimeout(() => finish(false), 1400)
  }
  return {
    stop: () => { over = true; clearInterval(timer) },
    key: (code, down) => {
      if (!down || over || busy) return
      const x = at % 4, y = Math.floor(at / 4)
      if (code === 'KeyA' || code === 'ArrowLeft') at = y * 4 + (x + 3) % 4
      else if (code === 'KeyD' || code === 'ArrowRight') at = y * 4 + (x + 1) % 4
      else if (code === 'KeyW' || code === 'ArrowUp') at = ((y + 3) % 4) * 4 + x
      else if (code === 'KeyS' || code === 'ArrowDown') at = ((y + 1) % 4) * 4 + x
      else if (code === 'Space' || code === 'Enter') return flip()
      else if (code === 'KeyR') { start.forEach((v, i) => { on[i] = v }); pressed = [] }
      else if (code === 'KeyX' || code === 'Escape') { over = true; return finish(false) }
      show()
    }
  }
}

// A fingerprint is drawn from its number: ridges around a core, bent by a few waves. The same number always gives the same picture.
function print(seed) {
  let a = seed >>> 0
  const rnd = () => { a = (a + 0x6D2B79F5) >>> 0; let x = Math.imul(a ^ (a >>> 15), 1 | a); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296 }
  const W = 200, H = 260
  const cx = W * (0.32 + rnd() * 0.36), cy = H * (0.32 + rnd() * 0.36), tall = 0.6 + rnd() * 0.5, gap = 9.5 + rnd() * 4, twist = (Math.floor(rnd() * 4) - 1) * gap / 6.28319 // whole turns, so that no seam shows
  const waves = [0, 1, 2].map(() => ({ x: (rnd() - 0.5) * 0.07, y: (rnd() - 0.5) * 0.07, p: rnd() * 6.3, s: 5 + rnd() * 9 }))
  const cv = h('canvas', { width: W, height: H })
  const ctx = cv.getContext('2d'), img = ctx.createImageData(W, H)
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const dx = x - cx, dy = (y - cy) * tall
    let r = Math.hypot(dx, dy) + twist * Math.atan2(dy, dx)
    for (const w of waves) r += Math.sin(x * w.x + y * w.y + w.p) * w.s
    const edge = 1 - Math.hypot((x - W / 2) / (W / 2), (y - H / 2) / (H / 2)) ** 6
    const v = clamp((Math.sin(r / gap * 6.283) + 0.25) * 2.2) * clamp(edge * 6)
    const i = (y * W + x) * 4
    img.data[i] = 45; img.data[i + 1] = 212; img.data[i + 2] = 191; img.data[i + 3] = v * 255
  }
  ctx.putImageData(img, 0, 0)
  return cv
}
function quarter(whole, part) {
  const w = whole.width / 2, hh = whole.height / 2
  const cv = h('canvas', { width: w, height: hh })
  cv.getContext('2d').drawImage(whole, ((part - 1) % 2) * w, Math.floor((part - 1) / 2) * hh, w, hh, 0, 0, w, hh)
  return cv
}

function hack({ puzzle, tries, seconds }) {
  box.className = 'hack'
  const time = h('b', { text: '' }), left = h('b', { text: String(tries) }), state = h('div', { class: 'state', role: 'status', text: t('hack_help') })
  const picked = new Set()
  let at = 0, busy = false, over = false
  const cells = puzzle.pieces.map(p => h('div', { class: 'cell' }, quarter(print(p.seed), p.part), h('em', { text: '✓' })))
  box.append(h('h2', { text: t('hack_title') }),
    h('div', { class: 'cols' }, h('div', { class: 'whole' }, print(puzzle.target)), h('div', { class: 'grid' }, ...cells)),
    h('div', { class: 'mrow' }, h('span', { text: t('hack_time') }), time), h('div', { class: 'mrow' }, h('span', { text: t('hack_tries') }), left), state,
    keys(['W A S D', 'hack_move'], ['Space', 'hack_pick'], ['Enter', 'hack_check'], ['X', 'stop']))
  const show = () => cells.forEach((c, i) => { c.className = 'cell' + (i === at ? ' at' : '') + (picked.has(i) ? ' on' : '') })
  show()
  const timer = countdown(time, seconds, () => { if (!over) { over = true; finish(false) } })
  async function check() {
    if (picked.size !== 4) return say(state, t('hack_four'), true)
    busy = true
    const res = await post('gameTry', { value: [...picked].map(i => i + 1) })
    busy = false
    if (over || !box.childElementCount) return
    if (res.ok) { over = true; return finish(true) }
    if (res.err === 'hack_wrong') { left.textContent = String(res.tries); return say(state, t('hack_wrong', res.right), true) }
    over = true
    say(state, t(res.err || 'err_generic', res.arg), true)
    setTimeout(() => finish(false), 1400)
  }
  return {
    stop: () => { over = true; clearInterval(timer) },
    key: (code, down) => {
      if (!down || over || busy) return
      const move = { KeyA: -1, ArrowLeft: -1, KeyD: 1, ArrowRight: 1, KeyW: -4, ArrowUp: -4, KeyS: 4, ArrowDown: 4 }[code]
      if (move) at = (at + move + 8) % 8
      else if (code === 'Space') { if (picked.has(at)) picked.delete(at); else if (picked.size < 4) picked.add(at); else say(state, t('hack_four'), true) }
      else if (code === 'Enter' || code === 'NumpadEnter') return check()
      else if (code === 'KeyX' || code === 'Escape') { over = true; return finish(false) }
      show()
    }
  }
}

/* ---------------------------------------------------------------- the camera while scouting */
const view = document.getElementById('camera')
let aim = null
function camera() {
  aim = h('div', { class: 'aim', text: t('camera_look') })
  view.replaceChildren(h('i', { class: 'c tl' }), h('i', { class: 'c tr' }), h('i', { class: 'c bl' }), h('i', { class: 'c br' }), h('i', { class: 'dot' }), aim,
    keys([t('camera_mouse'), 'camera_shoot'], [t('camera_wheel'), 'camera_zoom'], ['X', 'stop']))
  view.hidden = false
}

/* ---------------------------------------------------------------- messages and keys */
window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') side.hidden = true
  if (data.action === 'panel') { panel(data); side.hidden = false }
  if (data.action === 'close') { root.hidden = true; root.replaceChildren() }
  if (data.action === 'open') { S.labels = data.labels; S.busy = false; S.data = data.data; draw(); root.hidden = false }
  if (data.action === 'data' && !root.hidden) { S.data = data.data; draw() }
  if (data.action === 'camera') { S.labels = data.labels; camera() }
  if (data.action === 'cameraEnd') { view.hidden = true; view.replaceChildren(); aim = null }
  if (data.action === 'cameraAt' && aim) { aim.textContent = data.text ? '● ' + data.text : t('camera_look'); view.className = data.text ? 'hit' : '' }
  if (data.action === 'cameraFlash' && !view.hidden) { const f = h('div', { class: 'flash' }); view.append(f); setTimeout(() => f.remove(), 350) }
  if (data.action === 'gameClose') endGame()
  if (data.action === 'game') {
    endGame()
    S.labels = data.labels
    game = { computer, lasers, vault: hack }[data.kind](data)
    box.hidden = false
  }
})
window.addEventListener('keydown', e => {
  if (game) { e.preventDefault(); if (!e.repeat || e.code.startsWith('Arrow')) game.key(e.code, true); return }
  if (e.key === 'Escape' && !root.hidden) close()
})
window.addEventListener('keyup', e => game?.key(e.code, false))
