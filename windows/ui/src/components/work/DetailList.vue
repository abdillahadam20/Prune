<script setup lang="ts">
import { tr } from '../../language'
import GroupHeader from '../GroupHeader.vue'

const SHOWN = 30
defineProps<{ title: string; lines: { text: string; note?: string }[] }>()
</script>

<template>
  <section v-if="lines.length">
    <GroupHeader :title="title" :remark="String(lines.length)" />
    <ul class="text-[13.5px]">
      <li v-for="(line, index) in lines.slice(0, SHOWN)" :key="index" class="flex items-baseline gap-4 border-b border-line py-2.5">
        <span class="min-w-0 flex-1 break-words select-text">{{ line.text }}</span><span v-if="line.note" class="shrink-0 text-[12.5px] text-dim">{{ line.note }}</span>
      </li>
    </ul>
    <p v-if="lines.length > SHOWN" class="mt-2.5 text-[13px] text-dim">{{ tr(`and ${lines.length - SHOWN} more`, `dan ${lines.length - SHOWN} lagi`) }}</p>
  </section>
</template>
