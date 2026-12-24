<script setup lang="ts">
import { computed, type Component } from 'vue'
import { gigabytes } from '../language'

/**
 * What a size block says. The number grows with the block, and a big block gets a picture in its corner,
 * so it does not look empty.
 */
const props = defineProps<{ name: string; bytes: number; icon: Component; width: number; height: number }>()

const look = computed(() => {
  const { width, height } = props
  const padding = width < 90 || height < 60 ? 6 : 10
  // Long sizes such as "12.4 GB" have to fit too.
  const number = Math.min(Math.max(Math.min(width * 0.15, height * 0.2), 11), 34)
  const name = number > 18 ? 13.5 : 12
  const text = padding * 2 + name * 1.35 + number * 1.25
  const picture = Math.min(height - text - 6, width * 0.45, 84)
  return { padding, number, name, hasName: width >= 42 && height >= 26, hasNumber: width >= 52 && height >= text, picture: picture >= 22 ? picture * 0.8 : 0 }
})
</script>

<template>
  <span class="absolute inset-0 block overflow-hidden text-left leading-tight" :style="{ padding: `${look.padding}px` }">
    <template v-if="look.hasName">
      <span class="block truncate font-semibold" :style="{ fontSize: `${look.name}px` }">{{ name }}</span>
      <span v-if="look.hasNumber" class="block truncate tabular-nums" :class="look.number > 15 ? 'font-bold opacity-90' : 'opacity-70'" :style="{ fontSize: `${look.number}px` }">{{ gigabytes(bytes) }}</span>
      <component :is="icon" v-if="look.picture" :size="look.picture" :stroke-width="1.25" class="absolute opacity-20" :style="{ right: `${look.padding}px`, bottom: `${look.padding}px` }" />
    </template>
    <component :is="icon" v-else-if="Math.min(width, height) >= 20" :size="14" class="absolute top-1/2 left-1/2 -translate-1/2 opacity-45" />
  </span>
</template>
