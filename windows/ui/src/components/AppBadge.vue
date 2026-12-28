<script lang="ts">
import { ICON_SIDE, readIcon, type WithIcon } from '../api'
import { isLinux } from '../system'

/** Pixels on Windows; on Linux the picture file itself, as an address. */
type Icon = ImageData | string
/** Each icon is read once. The lists are drawn again every few seconds. */
const icons = new Map<string, Promise<Icon | null>>()

function drawn(bytes: ArrayBuffer): Icon | null {
  if (!isLinux) return bytes.byteLength === ICON_SIDE * ICON_SIDE * 4 ? new ImageData(new Uint8ClampedArray(bytes), ICON_SIDE) : null
  if (!bytes.byteLength) return null
  const all = new Uint8Array(bytes)
  let text = ''
  // In parts, because a function takes only so many values at once.
  for (let start = 0; start < all.length; start += 8192) text += String.fromCharCode(...all.subarray(start, start + 8192))
  // Every PNG starts with this. Inside an <img> an SVG cannot run anything.
  return `data:image/${text.startsWith('\x89PNG') ? 'png' : 'svg+xml'};base64,${btoa(text)}`
}

function iconOf(app: WithIcon) {
  const key = 'pid' in app ? `${app.pid} ${app.startedAt}` : app.id
  const known = icons.get(key)
  if (known) return known
  const icon = readIcon(app).then(drawn).catch(() => null)
  icons.set(key, icon)
  return icon
}
</script>

<script setup lang="ts">
import { computed, ref, shallowRef, watch, watchEffect } from 'vue'
import { color, type Tint } from '../colors'

/** The app's own icon. Without one, its first letter on a colour that stays the same for that app. */
const props = defineProps<{ app: WithIcon; size: number }>()

const icon = shallowRef<Icon | null>(null)
const canvas = ref<HTMLCanvasElement | null>(null)
watch(() => props.app, async (app) => {
  const found = await iconOf(app)
  if (app === props.app) icon.value = found
}, { immediate: true })
watchEffect(() => { if (icon.value && typeof icon.value !== 'string') canvas.value?.getContext('2d')?.putImageData(icon.value, 0, 0) }, { flush: 'post' })

const tints: Tint[] = ['blue', 'green', 'violet', 'amber', 'red']
const tint = computed(() => tints[[...props.app.name].reduce((sum, letter) => sum + letter.codePointAt(0)!, 0) % tints.length]!)
</script>

<template>
  <img v-if="typeof icon === 'string'" :src="icon" alt="" aria-hidden="true" class="shrink-0 object-contain" :style="{ width: `${size}px`, height: `${size}px` }" @error="icon = null" />
  <canvas v-else-if="icon" ref="canvas" aria-hidden="true" :width="ICON_SIDE" :height="ICON_SIDE" class="shrink-0" :style="{ width: `${size}px`, height: `${size}px` }" />
  <span v-else aria-hidden="true" class="grid shrink-0 place-items-center font-bold uppercase" :style="{ width: `${size}px`, height: `${size}px`, borderRadius: `${size * 0.24}px`, fontSize: `${size * 0.48}px`, color: color(tint), background: color(tint, 0.18) }">{{ [...app.name][0] }}</span>
</template>
