<script setup lang="ts">
import { LoaderCircle, RotateCw } from 'lucide-vue-next'
import { tr } from '../language'

/** `canRefresh` shows a button to look again. */
defineProps<{ title: string; remark?: string; note?: string; canRefresh?: boolean; isRefreshing?: boolean }>()
defineEmits<{ refresh: [] }>()
</script>

<template>
  <div class="flex items-center gap-2.5 border-b-[1.5px] border-ink/85 pb-2.5 text-[15px]">
    <h2 class="min-w-0 flex-1 truncate font-semibold">{{ title }}</h2><span class="truncate text-[13px] text-dim">{{ remark }}</span>
    <button v-if="canRefresh" type="button" :disabled="isRefreshing" :title="tr('Check again', 'Cek ulang')" :aria-label="tr(`Check ${title} again`, `Cek ulang ${title}`)"
      class="grid h-[26px] w-7 shrink-0 place-items-center rounded-[7px] border border-line bg-surface hover:bg-rail disabled:opacity-60" @click="$emit('refresh')">
      <component :is="isRefreshing ? LoaderCircle : RotateCw" :size="13" :stroke-width="2.25" :class="{ 'animate-spin': isRefreshing }" />
    </button>
  </div>
  <p v-if="note" class="max-w-[680px] pt-2.5 pb-1 text-[13px] text-dim">{{ note }}</p>
</template>
