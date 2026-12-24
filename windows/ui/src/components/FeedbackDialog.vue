<script setup lang="ts">
import { Check, MessageSquare, Star } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openFeedback, sendFeedback, type FeedbackKind } from '../api'
import { feedback } from '../feedback'
import { counted, language, tr } from '../language'
import AskDialog from './AskDialog.vue'

const emit = defineEmits<{ close: [] }>()
const step = ref<'writing' | 'sending' | 'sent' | 'offline' | 'refused'>('writing')
const kinds = computed(() => [
  { id: 'broken' as FeedbackKind, name: tr('Broken', 'Ada yang rusak') },
  { id: 'idea' as FeedbackKind, name: tr('An idea', 'Ide') },
  { id: 'other' as FeedbackKind, name: tr('Other', 'Lainnya') },
])
const isReady = computed(() => feedback.kind !== null && feedback.text.trim() !== '' && step.value !== 'sending')
const field = 'block w-full rounded-lg border border-line bg-surface px-[11px] py-2 text-[13.5px] text-ink placeholder:text-faint'

async function send() {
  if (!feedback.kind) return
  step.value = 'sending'
  try { step.value = await sendFeedback({ kind: feedback.kind, text: feedback.text, email: feedback.email, stars: feedback.stars }) } catch { step.value = 'offline' }
  if (step.value === 'sent') Object.assign(feedback, { kind: null, text: '', email: '', stars: null })
}
</script>

<template>
  <AskDialog v-if="step === 'sent'" key="sent" :icon="Check" :title="tr('Thank you', 'Terima kasih')" :action="tr('Done', 'Selesai')" :has-cancel="false" @cancel="emit('close')" @confirm="emit('close')">
    {{ tr('Your note has arrived.', 'Masukanmu sudah masuk.') }}
  </AskDialog>
  <AskDialog v-else key="form" :icon="MessageSquare" :title="tr('What should be better?', 'Apa yang perlu diperbaiki?')" :action="step === 'sending' ? tr('Sending…', 'Mengirim…') : tr('Send', 'Kirim')" :is-ready="isReady" @cancel="emit('close')" @confirm="send">
    <fieldset :disabled="step === 'sending'" class="space-y-2.5 pt-1.5">
      <div class="flex gap-1.5">
        <button v-for="kind in kinds" :key="kind.id" type="button" :aria-pressed="feedback.kind === kind.id" class="h-8 flex-1 rounded-lg text-[12.5px]" :class="feedback.kind === kind.id ? 'bg-brand font-semibold text-white' : 'bg-selected text-ink'" @click="feedback.kind = kind.id">{{ kind.name }}</button>
      </div>
      <textarea v-model="feedback.text" rows="5" maxlength="5000" :aria-label="tr('Tell us more', 'Ceritakan')" :placeholder="tr('Tell us more', 'Ceritakan')" :class="field" class="resize-none" />
      <div class="flex items-center gap-0.5 text-[13px] text-ink">
        <span class="mr-auto">{{ tr('Your rating (optional)', 'Nilai kamu (boleh kosong)') }}</span>
        <!-- A second click on the same star takes the rating back. -->
        <button v-for="star in 5" :key="star" type="button" :aria-label="counted(star, 'star', 'bintang')" :aria-pressed="feedback.stars === star" class="grid size-7 place-items-center" :class="star <= (feedback.stars ?? 0) ? 'text-accent' : 'text-faint'" @click="feedback.stars = feedback.stars === star ? null : star">
          <Star :size="18" :fill="star <= (feedback.stars ?? 0) ? 'currentColor' : 'none'" />
        </button>
      </div>
      <input v-model="feedback.email" type="email" maxlength="200" :aria-label="tr('Email, if you want a reply', 'Email, kalau mau dibalas')" :placeholder="tr('Email, if you want a reply', 'Email, kalau mau dibalas')" :class="field" />
      <div v-if="step === 'offline' || step === 'refused'" role="alert" class="text-[12.5px]">
        <p class="text-amber">{{ step === 'offline' ? tr('Not sent: no connection. Your text is still here.', 'Belum terkirim: tidak ada koneksi. Tulisanmu masih ada.') : tr('Not sent: the form did not accept it. Your text is still here.', 'Belum terkirim: formulirnya menolak. Tulisanmu masih ada.') }}</p>
        <button type="button" class="mt-1 font-medium text-accent" @click="openFeedback(language === 'id')">{{ tr('Send it on the website instead', 'Kirim lewat website saja') }}</button>
      </div>
      <p class="text-xs">{{ tr('Goes to a Google Form that only the people who make Prune can read, together with your system and the version of Prune. Leave out passwords and private file names.', 'Masuk ke Google Form yang hanya bisa dibaca pembuat Prune, bersama sistem dan versi Prune kamu. Jangan tulis kata sandi atau nama file pribadi.') }}</p>
    </fieldset>
  </AskDialog>
</template>
