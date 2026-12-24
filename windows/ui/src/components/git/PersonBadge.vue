<script setup lang="ts">
import { computed } from 'vue'
import { color, type Tint } from '../../colors'

/** The initials of a person, always in the same colour. */
const props = defineProps<{ name: string }>()

const tints: Tint[] = ['green', 'violet', 'blue', 'amber']
const initials = computed(() => props.name.split(/[^\p{L}\p{N}]+/u).filter(Boolean).slice(0, 2).map((word) => [...word][0]).join('').toUpperCase())
const tint = computed(() => tints[[...props.name].reduce((sum, letter) => (Math.imul(sum, 31) + letter.codePointAt(0)!) >>> 0, 7) % tints.length]!)
</script>

<template>
  <span role="img" :aria-label="name" class="grid size-[26px] shrink-0 place-items-center rounded-full text-[10.5px] font-bold" :style="{ color: color(tint), background: `color-mix(in srgb, ${color(tint)} 13%, var(--color-surface))` }">{{ initials }}</span>
</template>
