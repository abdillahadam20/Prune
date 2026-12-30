<script setup lang="ts">
import { ChevronRight } from 'lucide-vue-next'
import type { Component } from 'vue'

/** One line of work: icon, name, what is going on, size. A click opens it; what sits in `tick` stays apart. */
defineProps<{ icon: Component; tint: string; title: string; subtitle: string; place?: string; reason: string; size?: string; hint?: string }>()
defineEmits<{ open: [] }>()
</script>

<template>
  <div class="flex items-center gap-3.5 border-b border-line">
    <slot name="tick" />
    <button type="button" :title="hint" class="flex min-w-0 flex-1 items-center gap-3.5 py-3 text-left" @click="$emit('open')">
      <span class="grid size-8 shrink-0 place-items-center rounded-lg" :class="tint"><component :is="icon" :size="15" :stroke-width="2.25" /></span>
      <span class="min-w-0 flex-1"><span class="block truncate text-[15px] font-medium">{{ title }}</span><span class="block truncate text-[12.5px] text-dim">{{ subtitle }}</span><span v-if="place" class="block truncate text-[12.5px] text-dim">{{ place }}</span></span>
      <span class="line-clamp-3 w-[200px] shrink-0 text-[13px] break-words text-dim">{{ reason }}</span>
      <span v-if="size !== undefined" class="w-16 shrink-0 text-right text-[15px] font-medium">{{ size }}</span>
      <ChevronRight :size="15" class="shrink-0 text-faint" />
    </button>
  </div>
</template>
