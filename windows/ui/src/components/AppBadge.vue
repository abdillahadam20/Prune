<script setup lang="ts">
import { computed } from 'vue'
import { color, type Tint } from '../colors'

/** The first letter of an app on a colour that stays the same for that app. */
const props = defineProps<{ name: string; size: number }>()

const tints: Tint[] = ['blue', 'green', 'violet', 'amber', 'red']
const tint = computed(() => tints[[...props.name].reduce((sum, letter) => sum + letter.codePointAt(0)!, 0) % tints.length]!)
</script>

<template>
  <span aria-hidden="true" class="grid shrink-0 place-items-center font-bold uppercase" :style="{ width: `${size}px`, height: `${size}px`, borderRadius: `${size * 0.24}px`, fontSize: `${size * 0.48}px`, color: color(tint), background: color(tint, 0.18) }">{{ [...name][0] }}</span>
</template>
