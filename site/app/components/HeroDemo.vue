<script setup lang="ts">
// The hero demo: ticked items grow a branch into the plan, running the plan cuts them.
import { Button } from '@/components/ui/button'

const { t, n } = useI18n()

type Item = {
  key: string
  side: 'left' | 'right'
  size: number
  tone: 'green' | 'blue' | 'violet'
  icon: 'branch' | 'folder' | 'trash'
  checked: boolean
  trash?: boolean
  locked?: boolean
}

const items = reactive<Item[]>([
  { key: 'filters', side: 'left', size: 0.4, tone: 'green', icon: 'branch', checked: true },
  { key: 'invoice', side: 'left', size: 0.3, tone: 'green', icon: 'branch', checked: true },
  { key: 'checkout', side: 'left', size: 0, tone: 'blue', icon: 'branch', checked: false, locked: true },
  { key: 'gradle', side: 'right', size: 0.7, tone: 'green', icon: 'folder', checked: true },
  { key: 'caches', side: 'right', size: 0.5, tone: 'green', icon: 'folder', checked: true },
  { key: 'editor', side: 'right', size: 0.4, tone: 'violet', icon: 'trash', checked: false, trash: true },
])

const left = computed(() => items.filter(item => item.side === 'left'))
const right = computed(() => items.filter(item => item.side === 'right'))

const step = ref<'pick' | 'confirm' | 'done'>('pick')
const started = ref(0)
const demo = ref<HTMLElement | null>(null)
const plan = ref<HTMLElement | null>(null)
const paths: Array<SVGPathElement | null> = []
const nodes = new Map<string, HTMLElement>()

const ticked = (item: Item) => item.checked
const sum = (list: Item[]) => list.reduce((bytes, item) => bytes + item.size, 0)
const gb = (size: number) => `${n(size, size ? { minimumFractionDigits: 1, maximumFractionDigits: 1 } : {})}\u00A0GB`

const chosen = computed(() => items.filter(ticked))
const disk = computed(() => sum(chosen.value.filter(item => !item.trash)))
const trash = computed(() => sum(chosen.value.filter(item => item.trash)))
const done = computed(() => step.value === 'done')

const planTitle = computed(() => done.value ? t('demo.result') : t('demo.plan'))
const planTotal = computed(() => gb(disk.value || trash.value))
const planNote = computed(() => {
  if (step.value === 'confirm') return disk.value ? t('demo.cannotUndoDisk') : t('demo.cannotUndoTrash')
  const main = disk.value ? (done.value ? t('demo.deleted') : t('demo.ofDiskFreed'))
    : trash.value ? t('demo.movedToTrash') : t('demo.nothingSelected')
  return main + (disk.value && trash.value ? t('demo.plusTrash', { size: gb(trash.value) }) : '')
})
const goText = computed(() => {
  if (done.value) return t('demo.startOver')
  if (step.value === 'confirm') return disk.value ? t('demo.deleteNow') : t('demo.uninstallNow')
  if (!chosen.value.length) return t('demo.nothingToRun')
  if (disk.value && trash.value) return t('demo.cleanUpNow')
  if (disk.value) return t('demo.delete', { size: gb(disk.value) })
  return t('demo.uninstallOne')
})

function setNode(item: Item, el: unknown) {
  const node = el instanceof HTMLElement ? el : (el as { $el?: unknown } | null)?.$el
  if (node instanceof HTMLElement) nodes.set(item.key, node)
}

function setPath(i: number, el: unknown) {
  paths[i] = el instanceof SVGPathElement ? el : null
}

// offsetLeft/Top ignore the "gone" shift, so a cut item does not move its branch.
function place(element: HTMLElement) {
  let x = 0, y = 0
  const root = demo.value
  if (!root) return { x, y, w: 0, h: 0 }
  for (let e: HTMLElement | null = element; e && e !== root; e = e.offsetParent as HTMLElement | null) {
    x += e.offsetLeft
    y += e.offsetTop
  }
  return { x, y, w: element.offsetWidth, h: element.offsetHeight }
}

function layOut() {
  const center = plan.value
  if (!center) return
  const p = place(center)
  items.forEach((item, i) => {
    const node = nodes.get(item.key)
    const path = paths[i]
    if (!node || !path) return
    const n = place(node)
    const left = n.x < p.x + p.w / 2 && n.x + n.w / 2 < p.x + p.w / 2
    if (p.y > n.y + n.h) { // narrow screens: the plan sits below
      const x = n.x + n.w / 2, end = p.x + p.w / 2 + (left ? -14 : 14)
      path.setAttribute('d', `M${end} ${p.y}C${end} ${p.y - 50} ${x} ${p.y - 6} ${x} ${n.y + n.h}`)
    } else {
      const from = left ? p.x : p.x + p.w, to = left ? n.x + n.w : n.x, middle = (from + to) / 2
      const y = n.y + n.h / 2, end = p.y + p.h / 2 + (y - p.y - p.h / 2) * .3
      path.setAttribute('d', `M${from} ${end}C${middle} ${end} ${middle} ${y} ${to} ${y}`)
    }
  })
}

function run() {
  step.value = { pick: 'confirm', confirm: 'done', done: 'pick' }[step.value] as typeof step.value
}

function cancel() {
  step.value = 'pick'
  plan.value?.querySelector('button')?.focus()
}

let observer: ResizeObserver | undefined
const timers: Array<ReturnType<typeof setTimeout>> = []

onMounted(() => {
  paths.forEach(path => path?.setAttribute('pathLength', '1'))
  if (demo.value) {
    observer = new ResizeObserver(layOut)
    observer.observe(demo.value)
    layOut()
  }
  items.forEach((_item, i) => {
    timers.push(setTimeout(() => { started.value = i + 1 }, 250 + i * 130))
  })
})

onBeforeUnmount(() => {
  observer?.disconnect()
  timers.forEach(clearTimeout)
})
</script>

<template>
  <div
    ref="demo"
    class="relative mx-auto mt-12 grid max-w-[1120px] grid-cols-2 items-center justify-between gap-x-3.5 gap-y-[22px] px-gutter md:mt-16 md:grid-cols-[270px_316px_270px] md:gap-0"
  >
    <svg class="wires pointer-events-none absolute inset-0 h-full w-full overflow-visible" aria-hidden="true">
      <path
        v-for="(item, i) in items"
        :key="item.key"
        :ref="(el: unknown) => setPath(i, el)"
        :class="{ off: done || !item.checked, start: i >= started }"
      />
    </svg>
    <div class="grid gap-3.5 md:gap-[26px]">
      <DemoNode
        v-for="item in left"
        :key="item.key"
        :ref="el => setNode(item, el)"
        :label="t(`demo.items.${item.key}.label`)"
        :note="t(`demo.items.${item.key}.note`, { size: gb(item.size) })"
        :tone="item.tone"
        :icon="item.icon"
        :checked="item.checked"
        :locked="item.locked"
        :trash="item.trash"
        :dimmed="done && item.checked"
        :disabled="step !== 'pick'"
        @toggle="item.checked = !item.checked"
      />
    </div>
    <div
      ref="plan"
      class="relative flex flex-col rounded-3xl border border-border bg-white p-6 text-left shadow-[0_24px_50px_-28px] shadow-foreground/40 col-span-2 row-start-2 mt-11 min-h-[270px] md:order-none md:col-span-1 md:row-auto md:mt-0 md:min-h-[296px]"
    >
      <p class="text-[15.5px] text-muted-foreground">{{ planTitle }}</p>
      <output class="block text-[58px] leading-[1.1] font-bold tracking-[-.04em] tabular-nums">{{ planTotal }}</output>
      <p class="mt-1.5 min-h-12 text-[15.5px] text-muted-foreground" aria-live="polite">{{ planNote }}</p>
      <div class="mt-auto grid gap-2">
        <Button
          class="min-h-12 w-full rounded-xl text-[17px] font-semibold disabled:bg-secondary disabled:text-muted-foreground disabled:opacity-100"
          type="button"
          :disabled="!chosen.length"
          @click="run"
        >{{ goText }}</Button>
        <Button
          variant="secondary"
          class="min-h-12 w-full rounded-xl text-[17px] font-semibold"
          type="button"
          :hidden="step !== 'confirm'"
          @click="cancel"
        >{{ t('demo.cancel') }}</Button>
      </div>
    </div>
    <div class="grid gap-3.5 md:gap-[26px]">
      <DemoNode
        v-for="item in right"
        :key="item.key"
        :ref="el => setNode(item, el)"
        :label="t(`demo.items.${item.key}.label`)"
        :note="t(`demo.items.${item.key}.note`, { size: gb(item.size) })"
        :tone="item.tone"
        :icon="item.icon"
        :checked="item.checked"
        :locked="item.locked"
        :trash="item.trash"
        :dimmed="done && item.checked"
        :disabled="step !== 'pick'"
        @toggle="item.checked = !item.checked"
      />
    </div>
  </div>
</template>

<style scoped>
/* The branch drawing, which classes cannot describe well. */
.wires path {
  fill: none;
  stroke: var(--color-gone);
  stroke-width: 5;
  stroke-linecap: round;
  stroke-dasharray: 1;
  stroke-dashoffset: 0;
  transition: stroke-dashoffset .6s cubic-bezier(.6, 0, .3, 1), stroke .2s;
}
.wires path.off { stroke-dashoffset: 1; }
.wires path.start { stroke-dashoffset: 1; }
</style>
