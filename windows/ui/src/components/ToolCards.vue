<script setup lang="ts" generic="Id extends string">
import type { Component } from 'vue'

/** A row of large buttons at the top of a screen. One is selected. */
defineProps<{ cards: { id: Id; icon: Component; title: string; note: string; value?: string; isEnabled?: boolean; tour?: string }[] }>()
const selected = defineModel<Id>({ required: true })

const look = (id: Id, isEnabled: boolean) => !isEnabled ? 'pane bg-rail text-faint cursor-default' : id === selected.value ? 'bg-brand text-white' : 'pane bg-rail text-ink hover:bg-selected'
</script>

<template>
  <div class="flex gap-2.5">
    <button v-for="card in cards" :key="card.id" type="button" :data-tour="card.tour" :disabled="card.isEnabled === false" :aria-pressed="selected === card.id"
      class="relative mb-[9px] flex h-[92px] min-w-0 flex-1 flex-col rounded-[13px] p-4 text-left wide:h-[104px]" :class="look(card.id, card.isEnabled !== false)" @click="selected = card.id">
      <span class="flex w-full items-start justify-between gap-2">
        <component :is="card.icon" :size="21" :stroke-width="1.75" class="shrink-0" />
        <span v-if="card.value" class="-mt-1 truncate text-[19px] font-bold tabular-nums wide:text-[21px]">{{ card.value }}</span>
      </span>
      <span class="mt-auto w-full truncate text-[15px] leading-[19px] font-semibold">{{ card.title }}</span>
      <span class="w-full truncate text-[12.5px] leading-[17px]" :class="card.isEnabled === false ? '' : selected === card.id ? 'text-white/80' : 'text-dim'">{{ card.note }}</span>
      <i v-if="selected === card.id && card.isEnabled !== false" class="absolute top-full left-6 border-x-[9px] border-t-[9px] border-x-transparent border-t-brand" />
    </button>
  </div>
</template>
