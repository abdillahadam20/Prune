<script lang="ts">
import { readThumbnail, type FolderEntry } from '../../api'

/** The newest ones, so that scrolling back is quick without keeping every picture in memory. */
const pictures = new Map<string, Promise<ImageData | null>>()
const waiting: (() => void)[] = []
let running = 0

/** A few at a time, because Windows makes each picture on the spot. */
async function inTurn<T>(work: () => Promise<T>): Promise<T> {
  if (running >= 4) await new Promise<void>((go) => waiting.push(go))
  running++
  try { return await work() } finally { running--; waiting.shift()?.() }
}

function pictureOf(entry: FolderEntry, isLarge: boolean) {
  const key = `${isLarge} ${entry.touchedAt} ${entry.path}`
  const known = pictures.get(key)
  if (known) return known
  const picture = inTurn(() => readThumbnail(entry.path, isLarge)).then((bytes) => {
    if (bytes.byteLength < 8) return null
    const size = new DataView(bytes)
    const [width, height] = [size.getUint32(0, true), size.getUint32(4, true)]
    return bytes.byteLength === 8 + width * height * 4 ? new ImageData(new Uint8ClampedArray(bytes, 8), width, height) : null
  }).catch(() => null)
  pictures.set(key, picture)
  if (pictures.size > 120) pictures.delete(pictures.keys().next().value!)
  return picture
}
</script>

<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref, shallowRef, watch, watchEffect } from 'vue'
import { color } from '../../colors'
import { kinds } from '../../files'

/** The picture Windows has of a file, or a symbol for its kind. */
const props = defineProps<{ entry: FolderEntry; symbolSize: number; isOnCard?: boolean; isLarge?: boolean }>()

const box = ref<HTMLElement | null>(null)
const canvas = ref<HTMLCanvasElement | null>(null)
const picture = shallowRef<ImageData | null>(null)
const isNear = ref(false)
const observer = new IntersectionObserver((seen) => { isNear.value = seen.at(-1)!.isIntersecting }, { rootMargin: '300px' })
onMounted(() => { if (box.value) observer.observe(box.value) })
onBeforeUnmount(() => observer.disconnect())
watch([isNear, () => props.entry], async ([near, entry]) => {
  // Let go of what is far off the screen.
  if (!near || !['picture', 'video', 'document'].includes(entry.kind) || entry.blocker === 'cloud') { picture.value = null; return }
  const found = await pictureOf(entry, !!props.isLarge)
  if (entry === props.entry && isNear.value) picture.value = found
}, { immediate: true })
watchEffect(() => { if (picture.value) canvas.value?.getContext('2d')?.putImageData(picture.value, 0, 0) }, { flush: 'post' })
</script>

<template>
  <span ref="box" aria-hidden="true" class="relative grid place-items-center overflow-hidden" :style="{ background: isOnCard ? 'var(--color-surface)' : color(kinds[entry.kind].tint, 0.12), color: color(kinds[entry.kind].tint) }">
    <canvas v-if="picture" ref="canvas" :width="picture.width" :height="picture.height" class="absolute inset-0 size-full object-cover" :class="{ 'object-top': entry.kind === 'document' }" />
    <component :is="kinds[entry.kind].icon" v-else :size="symbolSize" :stroke-width="1.5" />
  </span>
</template>
