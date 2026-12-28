<script setup lang="ts">
import { onBeforeUnmount, onMounted, useTemplateRef, watch } from 'vue'
import { useSize } from '../../size'

/** Goes up beside the growing tree while a scan runs around New Year, with a few more once it is done. */
const props = defineProps<{ isDone: boolean }>()
const canvas = useTemplateRef<HTMLCanvasElement>('canvas')
const size = useSize(canvas)
const colors = ['#f2a516', '#f0624d', '#3dbb74', '#4c93f0', '#a26bf0']
const PERIOD = 2.4, CLIMB = 0.28, FRAME = 1000 / 30
const isStill = matchMedia('(prefers-reduced-motion: reduce)').matches
const began = performance.now()
let finished: number | null = null
let frame = 0
let last = 0

/** One rocket after another: it climbs, bursts, and its sparks sink and fade. */
function shoot(context: CanvasRenderingContext2D, shot: number, seconds: number) {
  if (seconds < 0) return
  const { width, height } = size
  const round = Math.floor(seconds / PERIOD), phase = seconds / PERIOD - round
  // The same numbers for the whole flight, others for the next one.
  const chance = (salt: number) => { const value = Math.sin(shot * 127 + round * 311 + salt * 74 + 1) * 43758.5453; return value - Math.floor(value) }
  const radius = height * (0.2 + 0.14 * chance(1))
  const x = radius + (shot % 4 + 0.2 + 0.6 * chance(2)) / 4 * Math.max(width - 2 * radius, 0), y = radius + chance(3) * height * 0.22
  const line = (fromX: number, fromY: number, toX: number, toY: number) => { context.beginPath(); context.moveTo(fromX, fromY); context.lineTo(toX, toY); context.stroke() }
  context.strokeStyle = colors[(shot + round) % colors.length]!

  if (phase < CLIMB) {
    const left = (1 - phase / CLIMB) ** 2, at = y + (height - y) * left
    context.globalAlpha = 0.8
    line(x, at, x, Math.min(at + 4 + 16 * left, height))
    return
  }
  const age = (phase - CLIMB) / (1 - CLIMB)
  context.globalAlpha = 1 - age * age
  for (let spark = 0; spark < 18; spark++) {
    const angle = spark * Math.PI / 9, reach = radius * (spark % 2 ? 0.66 : 1)
    const place = (age: number) => { const far = reach * (1 - (1 - age) ** 3); return [x + Math.cos(angle) * far, y + Math.sin(angle) * far + height * 0.14 * age * age] as const }
    line(...place(Math.max(age - 0.16, 0)), ...place(age))
  }
}

function draw(now: number) {
  const element = canvas.value, context = element?.getContext('2d')
  if (!element || !context || !size.width) return
  const wide = Math.round(size.width * devicePixelRatio), high = Math.round(size.height * devicePixelRatio)
  if (element.width !== wide || element.height !== high) Object.assign(element, { width: wide, height: high })
  context.setTransform(devicePixelRatio, 0, 0, devicePixelRatio, 0, 0)
  context.clearRect(0, 0, size.width, size.height)
  context.lineWidth = 2.2
  context.lineCap = 'round'
  for (let shot = 0; shot < 4; shot++) shoot(context, shot, (now - began) / 1000 - shot * 0.55)
  if (finished !== null && !isStill) for (let shot = 4; shot < 9; shot++) shoot(context, shot, (now - finished) / 1000 - (shot - 4) * 0.16)
}

function run(now: number) {
  frame = requestAnimationFrame(run)
  if (now - last < FRAME - 4) return
  last = now
  draw(now)
}

watch(() => props.isDone, (isDone) => { finished = isDone ? performance.now() : null }, { immediate: true })
// Without motion, three bursts that hang still.
watch(size, () => { if (isStill) draw(began + 2200) })
onMounted(() => { if (!isStill) frame = requestAnimationFrame(run) })
onBeforeUnmount(() => cancelAnimationFrame(frame))
</script>

<template><canvas ref="canvas" aria-hidden="true" class="pointer-events-none" /></template>
