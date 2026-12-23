<script setup lang="ts">
import { language, tr, type Language } from '../language'

const options: [Language, string][] = [['en', 'English'], ['id', 'Indonesia']]
</script>

<template>
  <div role="group" :aria-label="tr('Language', 'Bahasa')" class="flex gap-0.5 rounded-[9px] bg-selected p-[3px] text-[12.5px]">
    <button v-for="[code, name] in options" :key="code" :aria-pressed="language === code" class="h-[26px] flex-1 rounded-[6.5px]"
      :class="language === code ? 'bg-white font-semibold shadow-sm' : 'text-dim'" @click="language = code">
      {{ name }}
    </button>
  </div>
</template>
