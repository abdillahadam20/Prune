<script setup lang="ts">
import { Sparkles } from 'lucide-vue-next'
import { tr } from '../language'
import { news } from '../news'
import { updates } from '../updates'
import AskDialog from './AskDialog.vue'

const emit = defineEmits<{ close: [] }>()
</script>

<template>
  <AskDialog :icon="Sparkles" :title="tr('What’s new', 'Yang baru')" :action="tr('Close', 'Tutup')" :has-cancel="false" @cancel="emit('close')" @confirm="emit('close')">
    <div class="mt-3 max-h-[420px] space-y-5 overflow-y-auto pr-2">
      <section v-for="{ version, lines } in news()" :key="version">
        <h3 class="flex justify-between border-b border-line pb-2 text-[15px] font-semibold text-ink">{{ version }}<span v-if="version === updates.version" class="text-[12.5px] font-normal text-dim">{{ tr('you have this one', 'versi kamu sekarang') }}</span></h3>
        <ul class="mt-2.5 list-disc space-y-1.5 pl-4 marker:text-faint"><li v-for="line in lines" :key="line">{{ line }}</li></ul>
      </section>
    </div>
  </AskDialog>
</template>
