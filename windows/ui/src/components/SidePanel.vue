<script setup lang="ts">
import { ShieldCheck } from 'lucide-vue-next'

/** What happens to the numbers when the user goes on. Sits right of a list. */
defineProps<{
  title: string
  headline: string
  caption: string
  bar: { share: number; color: string }[]
  lines: { name: string; color: string; value: string }[]
  note?: string
}>()
</script>

<template>
  <section class="rounded-2xl bg-rail p-6">
    <h2 class="truncate text-sm text-dim">{{ title }}</h2>
    <p class="mt-1 truncate text-[32px] leading-tight font-bold tracking-tight">{{ headline }}</p>
    <p class="mt-1 text-[13px] text-dim">{{ caption }}</p>
    <div class="mt-4 flex h-10 gap-[3px]" aria-hidden="true">
      <i v-for="(part, index) in bar.filter(({ share }) => share > 0)" :key="index" class="rounded-md" :style="{ flex: `${part.share} 0 0`, background: part.color }" />
    </div>
    <ul v-if="lines.length" class="mt-[18px] text-[13.5px]">
      <li v-for="line in lines" :key="line.name" class="flex h-[35px] items-center gap-2 border-b border-line">
        <i class="size-2.5 shrink-0 rounded-sm" :style="{ background: line.color }" /><span class="min-w-0 flex-1 truncate">{{ line.name }}</span><span class="font-medium tabular-nums">{{ line.value }}</span>
      </li>
    </ul>
    <p v-if="note" class="mt-3.5 flex gap-2 text-[13px] text-dim"><ShieldCheck :size="15" class="mt-0.5 shrink-0 text-accent" />{{ note }}</p>
    <slot />
  </section>
</template>
