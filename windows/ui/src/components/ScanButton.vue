<script setup lang="ts">
import { LoaderCircle, RotateCw } from 'lucide-vue-next'
import { tr } from '../language'

defineProps<{ isBusy: boolean; disabled?: boolean }>()
defineEmits<{ scan: [] }>()
</script>

<template>
  <button type="button" :disabled="isBusy || disabled" class="flex h-8 items-center gap-1.5 rounded-lg border border-line px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="$emit('scan')">
    <component :is="isBusy ? LoaderCircle : RotateCw" :size="14" :class="{ 'animate-spin': isBusy }" />{{ tr('Scan again', 'Pindai ulang') }}
  </button>
</template>
