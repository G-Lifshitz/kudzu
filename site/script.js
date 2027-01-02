// Rows of the pictures in art/, made by Tests/KudzuTests/WebsitePictures.swift.
const ages = [0, 8, 20, 30, 45, 90, 130], blooms = 8
const editions = {
  free: { jungle: 'Jungle', forest: 'Forest', desert: 'Desert', ocean: 'Ocean', snow: 'Winter', spring: 'Spring', summer: 'Summer', autumn: 'Autumn' },
  plus: { pirates: 'Pirate Cove', bombsite: 'Bomb Site', lawn: 'Zombie Lawn', railyard: 'Rail Yard', blocks: 'Blocks' },   // its art comes from Kudzu Plus
}
const age = document.getElementById('age'), days = document.getElementById('days'), ground = document.getElementById('ground'), film = document.getElementById('film')
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
let playing

// Each folder remembers the day it was last opened, like the app does.
const files = ['Old drafts', 'Taxes 2019', 'Misc', 'To sort'].map((name, col) => {
  const button = document.createElement('button'), pic = document.createElement('i'), label = document.createElement('span'), small = document.createElement('small')
  button.className = 'file'; button.type = 'button'
  pic.className = 'pic'; pic.style.setProperty('--col', col)
  label.append(name, small); button.append(pic, label)
  document.getElementById('files').append(button)
  const file = { pic, small, opened: 0, late: col * 6, blooming: false }
  button.addEventListener('click', () => { stop(); open(file) })
  return file
})

const count = n => n === 1 ? '1 day' : n + ' days'
const ignored = f => Math.max(0, age.value - f.opened - (f.opened ? 0 : f.late))
const rowFor = n => ages.findLastIndex(a => a <= n)

function draw() {
  days.textContent = count(+age.value)
  age.setAttribute('aria-valuetext', days.textContent)
  for (const f of files) {
    if (+age.value < f.opened) f.opened = 0
    f.small.textContent = f.blooming ? 'opened' : count(ignored(f))
    f.pic.classList.toggle('open', f.blooming)
    if (!f.blooming) f.pic.style.setProperty('--row', rowFor(ignored(f)))
  }
}

function open(f) {
  if (f.blooming) return
  const old = ignored(f) >= 30
  f.opened = +age.value || 0
  if (!old || calm) return draw()
  f.blooming = true; f.pic.style.setProperty('--row', 0); draw()
  let i = 0
  const timer = setInterval(() => {
    if (i === blooms) { clearInterval(timer); f.blooming = false; return draw() }
    f.pic.style.setProperty('--row', i++)
  }, 170)
}

function choose(scene) {
  const sheet = new Image(), land = new Image()
  sheet.src = `art/folders-${scene}.webp`; land.src = `art/ground-${scene}.webp`
  const show = () => {
    if (wanted !== scene) return
    document.body.dataset.scene = scene
    document.body.style.setProperty('--sheet', `url("${sheet.src}")`)
    document.body.style.setProperty('--bloom', `url("${new URL(`art/bloom-${scene}.webp`, location)}")`)
    ground.src = land.src
    live(scene)
  }
  wanted = scene
  for (const b of document.querySelectorAll('#scenes button')) b.setAttribute('aria-pressed', b.value === scene)
  return Promise.all([sheet.decode(), land.decode()]).then(show, show)
}
let wanted

// The strip of ground comes alive once its film is here, if you like things moving and aren't saving data.
function live(scene) {
  film.hidden = true; film.removeAttribute('src')
  if (calm || navigator.connection?.saveData) return
  film.onload = () => { film.hidden = wanted !== scene }
  film.src = `art/film-${scene}.webp`
}

const title = document.title
let edition
function turn(to) {
  if (edition === to) return
  edition = document.body.dataset.edition = to
  document.title = to === 'plus' ? 'Kudzu Plus: coming soon' : title
  for (const name in editions) {
    const link = document.getElementById('to-' + name)
    if (name === to) link.setAttribute('aria-current', 'true'); else link.removeAttribute('aria-current')
  }
  document.getElementById('scenes').replaceChildren(...Object.entries(editions[to]).map(([value, name]) => {
    const b = document.createElement('button')
    b.type = 'button'; b.value = value; b.textContent = name
    b.addEventListener('click', () => choose(value))
    return b
  }))
  stop(); age.value = 0
  for (const f of files) f.opened = 0
  draw()
  choose(Object.keys(editions[to])[0]).then(() => { if (edition === to) play() })
}
// The address says which one it is, so Back works and either can be linked to.
function follow() {
  const at = location.hash
  if (at === '#plus' || at === '#making') turn('plus')
  else if (at === '#kudzu' || at === '#install' || !at || !edition) turn('free')
}
addEventListener('hashchange', follow)

function stop() { cancelAnimationFrame(playing) }
age.addEventListener('input', () => { stop(); draw() })

// Lets the months go by once, unless you'd rather things kept still.
function play() {
  if (+age.value) return draw()
  if (calm || location.hash === '#old') { age.value = 130; return draw() }
  let from
  const step = now => {
    from ??= now
    const t = Math.min(1, Math.max(0, now - from - 600) / 5500)
    age.value = Math.round(130 * t); draw()
    if (t < 1) playing = requestAnimationFrame(step)
  }
  playing = requestAnimationFrame(step)
}
follow()
