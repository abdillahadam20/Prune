<script lang="ts">
import { ICON_SIDE, readIcon, type InstalledApp, type OpenApp } from '../api'

/** Each icon is read once. The lists are drawn again every few seconds. */
const icons = new Map<string, Promise<ImageData | null>>()

function iconOf(app: InstalledApp | OpenApp) {
  const key = 'pid' in app ? `${app.pid} ${app.startedAt}` : app.id
  const known = icons.get(key)
  if (known) return known
  const icon = readIcon(app).then((pixels) => pixels.byteLength === ICON_SIDE * ICON_SIDE * 4 ? new ImageData(new Uint8ClampedArray(pixels), ICON_SIDE) : null, () => null)
  icons.set(key, icon)
  return icon
}
</script>

<script setup lang="ts">
import { computed, ref, watch, watchEffect } from 'vue'
import { color, type Tint } from '../colors'

/** The app's own icon. Without one, its first letter on a colour that stays the same for that app. */
const props = defineProps<{ app: InstalledApp | OpenApp; size: number }>()

const icon = ref<ImageData | null>(null)
const canvas = ref<HTMLCanvasElement | null>(null)
watch(() => props.app, async (app) => {
  const found = await iconOf(app)
  if (app === props.app) icon.value = found
}, { immediate: true })
watchEffect(() => { if (icon.value) canvas.value?.getContext('2d')?.putImageData(icon.value, 0, 0) }, { flush: 'post' })

const tints: Tint[] = ['blue', 'green', 'violet', 'amber', 'red']
const tint = computed(() => tints[[...props.app.name].reduce((sum, letter) => sum + letter.codePointAt(0)!, 0) % tints.length]!)
</script>

<template>
  <canvas v-if="icon" ref="canvas" aria-hidden="true" :width="ICON_SIDE" :height="ICON_SIDE" class="shrink-0" :style="{ width: `${size}px`, height: `${size}px` }" />
  <span v-else aria-hidden="true" class="grid shrink-0 place-items-center font-bold uppercase" :style="{ width: `${size}px`, height: `${size}px`, borderRadius: `${size * 0.24}px`, fontSize: `${size * 0.48}px`, color: color(tint), background: color(tint, 0.18) }">{{ [...app.name][0] }}</span>
</template>
