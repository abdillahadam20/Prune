<script setup lang="ts">
import { Sparkles } from 'lucide-vue-next'
import { computed } from 'vue'
import { tr } from '../language'
import { answerGlass, glassOffer } from '../theme'

/** Never in the way of the screen, and gone for good once it is answered. */
const isTrying = computed(() => glassOffer.value === 'trying')
</script>

<template>
  <section aria-labelledby="glass-title" class="fixed right-6 bottom-6 z-20 w-[360px] rounded-2xl border border-line bg-solid p-5 shadow-2xl">
    <h2 id="glass-title" class="flex items-center gap-2 text-base font-bold"><Sparkles :size="18" class="shrink-0 text-accent" />{{ isTrying ? tr('Do you like the glass look?', 'Suka tampilan kaca ini?') : tr('New: a glass look', 'Ada tampilan baru: kaca') }}</h2>
    <p class="mt-2 text-[13px] leading-relaxed text-dim">{{ isTrying ? tr('Go back whenever you like: it is a switch in the settings, the gear at the top right.', 'Kamu bisa ganti kapan saja lewat pengaturan, ikon gerigi di kanan atas.') : tr('Cards become see-through, over soft colours. Words can be a little harder to read.', 'Kartunya jadi tembus pandang di atas warna yang lembut. Tulisan bisa sedikit lebih susah dibaca.') }}</p>
    <div class="mt-4 flex justify-end gap-2 text-[13px]">
      <button type="button" class="h-8 rounded-lg border border-line px-3 font-medium hover:bg-rail" @click="answerGlass(false)">{{ isTrying ? tr('Go back', 'Kembali seperti semula') : tr('No, thanks', 'Tidak, makasih') }}</button>
      <button type="button" class="h-8 rounded-lg bg-brand px-4 font-semibold text-white" @click="answerGlass(true)">{{ isTrying ? tr('Keep it', 'Pakai terus') : tr('Try it', 'Coba') }}</button>
    </div>
  </section>
</template>
