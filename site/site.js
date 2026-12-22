// The hero demo: ticked items grow a branch into the plan, running the plan cuts them.
const demo = document.getElementById('demo')
const wires = demo.querySelector('.wires')
const plan = demo.querySelector('.planbox')
const items = [...demo.querySelectorAll('button.node')]
const [title, total, note, go, cancel] = ['title', 'total', 'note', 'go', 'cancel'].map(id => document.getElementById(id))
let step = 'pick'

const ticked = item => item.getAttribute('aria-pressed') === 'true'
const sum = list => list.reduce((bytes, item) => bytes + Number(item.dataset.size), 0)
const gb = size => size ? size.toFixed(1) + ' GB' : '0 GB'

const paths = items.map(() => {
  const path = document.createElementNS('http://www.w3.org/2000/svg', 'path')
  path.setAttribute('pathLength', 1)
  path.classList.add('start')
  return wires.appendChild(path)
})

// offsetLeft/Top ignore the "gone" shift, so a cut item does not move its branch.
function place(element) {
  let x = 0, y = 0
  for (let e = element; e !== demo; e = e.offsetParent) { x += e.offsetLeft; y += e.offsetTop }
  return { x, y, w: element.offsetWidth, h: element.offsetHeight }
}

function layOut() {
  const p = place(plan)
  items.forEach((item, i) => {
    const n = place(item)
    const left = n.x < p.x + p.w / 2 && n.x + n.w / 2 < p.x + p.w / 2
    if (p.y > n.y + n.h) { // narrow screens: the plan sits below
      const x = n.x + n.w / 2, end = p.x + p.w / 2 + (left ? -14 : 14)
      paths[i].setAttribute('d', `M${end} ${p.y}C${end} ${p.y - 50} ${x} ${p.y - 6} ${x} ${n.y + n.h}`)
    } else {
      const from = left ? p.x : p.x + p.w, to = left ? n.x + n.w : n.x, middle = (from + to) / 2
      const y = n.y + n.h / 2, end = p.y + p.h / 2 + (y - p.y - p.h / 2) * .3
      paths[i].setAttribute('d', `M${from} ${end}C${middle} ${end} ${middle} ${y} ${to} ${y}`)
    }
  })
}

function draw() {
  const chosen = items.filter(ticked)
  const disk = sum(chosen.filter(item => !('trash' in item.dataset)))
  const trash = sum(chosen.filter(item => 'trash' in item.dataset))
  const done = step === 'done'
  items.forEach((item, i) => {
    paths[i].classList.toggle('off', done || !ticked(item))
    item.classList.toggle('gone', done && ticked(item))
    item.disabled = step !== 'pick'
  })
  title.textContent = done ? 'Result' : 'Plan'
  total.textContent = gb(disk || trash)
  const main = disk ? (done ? 'deleted' : 'of disk freed') : trash ? 'moved to the Trash' : 'Nothing selected yet'
  note.textContent = step === 'confirm'
    ? (disk ? 'Tasks and caches cannot be brought back.' : 'You can still put it back from the Trash.')
    : main + (disk && trash ? `, plus ${gb(trash)} to the Trash` : '')
  go.disabled = !chosen.length
  go.textContent = done ? 'Start over' : step === 'confirm' ? (disk ? 'Delete now' : 'Uninstall now')
    : !chosen.length ? 'Nothing to run' : disk && trash ? 'Clean up now…' : disk ? `Delete ${gb(disk)}…` : 'Uninstall 1 app…'
  cancel.hidden = step !== 'confirm'
}

items.forEach(item => item.addEventListener('click', () => {
  item.setAttribute('aria-pressed', !ticked(item))
  draw()
}))
go.addEventListener('click', () => {
  step = { pick: 'confirm', confirm: 'done', done: 'pick' }[step]
  draw()
})
cancel.addEventListener('click', () => { step = 'pick'; draw(); go.focus() })
note.setAttribute('aria-live', 'polite')

new ResizeObserver(layOut).observe(demo)
layOut()
draw()
setTimeout(() => paths.forEach((path, i) => setTimeout(() => path.classList.remove('start'), i * 130)), 250)

// Screens
const tabs = [...document.querySelectorAll('[role=tab]')]
const shot = document.getElementById('shot')
function show(tab) {
  tabs.forEach(other => { other.setAttribute('aria-selected', other === tab); other.tabIndex = other === tab ? 0 : -1 })
  shot.src = `img/screen-${tab.dataset.screen}.png`
  shot.alt = `Prune's ${tab.textContent} screen`
  document.getElementById('screentext').textContent = tab.dataset.text
}
tabs.forEach((tab, i) => {
  tab.addEventListener('click', () => show(tab))
  tab.addEventListener('keydown', event => {
    const move = { ArrowRight: 1, ArrowLeft: -1 }[event.key]
    if (!move) return
    const next = tabs[(i + move + tabs.length) % tabs.length]
    next.focus()
    show(next)
  })
})
addEventListener('load', () => tabs.forEach(tab => { new Image().src = `img/screen-${tab.dataset.screen}.png` }))
