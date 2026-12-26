<script setup lang="ts">
import { Coffee, Heart } from 'lucide-vue-next'
import { openSupport } from '../api'

const pages = [{ id: 'github', name: 'GitHub Sponsors', icon: Heart }, { id: 'saweria', name: 'Saweria', icon: Coffee }] as const
</script>

<template>
  <div class="flex flex-wrap gap-2 text-[13px]">
    <button v-for="page in pages" :key="page.id" type="button" class="flex h-8 items-center gap-1.5 rounded-lg border border-line px-2.5 font-medium whitespace-nowrap text-ink hover:bg-rail" @click="openSupport(page.id)"><component :is="page.icon" :size="14" />{{ page.name }}</button>
  </div>
</template>
