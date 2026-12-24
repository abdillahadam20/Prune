<script setup lang="ts">
import type { Component } from 'vue'
defineProps<{ icon: Component; isMain?: boolean }>()
</script>

<template>
  <button type="button" class="flex h-[38px] items-center gap-2 rounded-[9px] border px-3.5 text-[13.5px] font-medium disabled:opacity-45" :class="isMain ? 'border-brand bg-brand text-white' : 'border-line bg-surface hover:bg-rail'">
    <component :is="icon" :size="15" /><slot />
  </button>
</template>
