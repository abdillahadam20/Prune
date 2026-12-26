<script setup lang="ts">
import { computed } from 'vue'
import { tr } from '../language'
import { news } from '../news'
import { updates } from '../updates'
import AskDialog from './AskDialog.vue'
import PruneMark from './PruneMark.vue'
import SupportLinks from './SupportLinks.vue'

/** Shown once after an update that brought something new. */
const emit = defineEmits<{ close: [] }>()
const lines = computed(() => news().find(({ version }) => version === updates.version)?.lines ?? [])
</script>

<template>
  <AskDialog :icon="PruneMark" :title="tr(`Prune is now ${updates.version}`, `Prune sekarang versi ${updates.version}`)" :action="tr('Close', 'Tutup')" :has-cancel="false" @cancel="emit('close')" @confirm="emit('close')">
    <ul v-if="lines.length" class="mb-4 list-disc space-y-1.5 border-b border-line pb-4 pl-4 marker:text-faint"><li v-for="line in lines" :key="line">{{ line }}</li></ul>
    <p class="font-semibold text-ink">{{ tr('Help Prune keep growing', 'Bantu Prune terus berkembang') }}</p>
    <p class="mt-1 mb-3">{{ tr('Prune is free, has no ads, and is made by one developer. If it helps you, your support keeps new features and fixes coming.', 'Prune gratis, tanpa iklan, dan dibuat oleh satu developer. Kalau Prune membantumu, dukunganmu bikin fitur baru dan perbaikannya terus jalan.') }}</p>
    <SupportLinks />
  </AskDialog>
</template>
