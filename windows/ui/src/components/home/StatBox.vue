<script setup lang="ts">
defineProps<{ count: number; label: string; tint: string }>()
</script>

<template>
  <span class="flex h-[62px] min-w-0 flex-1 flex-col justify-center rounded-[10px] bg-surface px-3.5"><span class="text-[28px] leading-8 font-bold tabular-nums" :class="tint">{{ count }}</span><span class="truncate text-xs text-dim">{{ label }}</span></span>
</template>
