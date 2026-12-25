<script setup lang="ts">
import { onBeforeUnmount, onMounted, useTemplateRef, watch } from 'vue'
import { useSize } from '../../size'

/** Falls for a few seconds and then hangs still, so an open window costs nothing. Fades away before it reaches anything marked `data-dry`. */
const SECONDS = 10
const canvas = useTemplateRef<HTMLCanvasElement>('canvas')
const size = useSize(canvas)

let seed = 23
const next = () => (seed = seed * 16807 % 2147483647) / 2147483647
const flakes = Array.from({ length: 170 }, (_, index) => ({ x: next(), y: next(), speed: 9 + next() * 14, radius: 1.4 + next() * 2.2, opacity: 0.4 + next() * 0.5, isStar: index % 5 === 0 }))

let frame = 0
let start = 0
let passed = 0

function draw() {
  const element = canvas.value, context = element?.getContext('2d')
  if (!element || !context) return
  const { width, height, left, top } = element.getBoundingClientRect()
  const dry = [...(element.parentElement?.querySelectorAll('[data-dry]') ?? [])].map((item) => {
    const box = item.getBoundingClientRect()
    return { left: box.left - left - 8, right: box.right - left + 8, top: box.top - top - 4, bottom: box.bottom - top + 4 }
  })
  element.width = width * devicePixelRatio
  element.height = height * devicePixelRatio
  context.scale(devicePixelRatio, devicePixelRatio)
  context.fillStyle = context.strokeStyle = getComputedStyle(element).color
  context.lineWidth = 1.4
  context.lineCap = 'round'
  for (const flake of flakes) {
    const x = flake.x * width, y = (flake.y * height + flake.speed * passed) % height
    const distance = Math.min(12, ...dry.map((box) => Math.hypot(Math.max(box.left - x, x - box.right, 0), Math.max(box.top - y, y - box.bottom, 0))))
    context.globalAlpha = flake.opacity * distance / 12
    context.beginPath()
    if (flake.isStar) {
      for (let arm = 0; arm < 3; arm++) {
        const angle = arm * Math.PI / 3 + 0.3, dx = Math.cos(angle) * flake.radius * 2.4, dy = Math.sin(angle) * flake.radius * 2.4
        context.moveTo(x - dx, y - dy)
        context.lineTo(x + dx, y + dy)
      }
      context.stroke()
    } else {
      context.arc(x, y, flake.radius, 0, 2 * Math.PI)
      context.fill()
    }
  }
}

function fall(now: number) {
  start ||= now
  passed = Math.min((now - start) / 1000, SECONDS)
  draw()
  if (passed < SECONDS) frame = requestAnimationFrame(fall)
}

// Light and dark have their own snow.
const look = new MutationObserver(draw)
onMounted(() => {
  look.observe(document.documentElement, { attributeFilter: ['data-theme'] })
  if (!matchMedia('(prefers-reduced-motion: reduce)').matches) frame = requestAnimationFrame(fall)
})
watch(size, draw)
onBeforeUnmount(() => { cancelAnimationFrame(frame); look.disconnect() })
</script>

<template><canvas ref="canvas" aria-hidden="true" class="pointer-events-none absolute -inset-x-10 -inset-y-[26px] -z-10 h-[calc(100%+52px)] w-[calc(100%+80px)] text-(--snow)" /></template>
