<script setup lang="ts">
defineProps<{ title: string; remark?: string; note?: string }>()
</script>

<template>
  <h2 class="flex justify-between gap-4 border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold"><span class="truncate">{{ title }}</span><span class="truncate text-[13px] font-normal text-dim">{{ remark }}</span></h2>
  <p v-if="note" class="max-w-[680px] pt-2.5 pb-1 text-[13px] text-dim">{{ note }}</p>
</template>
