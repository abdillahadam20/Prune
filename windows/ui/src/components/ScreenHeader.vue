<script setup lang="ts">
defineProps<{ title: string; subtitle: string }>()
</script>

<template>
  <header class="mb-7 flex items-start justify-between gap-4">
    <div class="flex min-w-0 flex-wrap items-baseline gap-x-3 gap-y-1">
      <h1 class="text-[26px] leading-tight font-bold tracking-tight wide:text-[30px]">{{ title }}</h1>
      <p class="text-[15px] text-dim">{{ subtitle }}</p>
    </div>
    <div class="flex shrink-0 gap-2"><slot /></div>
  </header>
</template>
