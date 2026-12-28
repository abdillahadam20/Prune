<script setup lang="ts">
import { Star } from '@lucide/vue'
import { Button } from '@/components/ui/button'

const { t } = useI18n()
const route = useRoute()

usePageSeo({ title: t('feedback.title'), description: t('feedback.description') })

const FORM = 'https://docs.google.com/forms/d/e/1FAIpQLSeiCjphQ3PvhQBpupQNojXpanr-UsBQFsMjjErON3kW-cLNGA'
/** The answers as the form knows them. They must match the form word for word. */
const kinds = { broken: 'Something is broken / Ada yang rusak', idea: 'An idea / Ide atau saran', other: 'Something else / Lainnya' }
const systems = ['Mac', 'Windows', 'Linux']

const note = reactive({ kind: '', text: '', system: '', email: '', stars: 0 })
const version = ref('')
const step = ref<'writing' | 'sending' | 'sent' | 'failed'>('writing')
const done = useTemplateRef('done')

/** The app opens this page with its system and version, so those two are known already. */
onMounted(() => {
  if (systems.includes(String(route.query.system))) note.system = String(route.query.system)
  if (/^\d+\.\d+\.\d+$/.test(String(route.query.version))) version.value = String(route.query.version)
})

async function send() {
  if (step.value === 'sending' || !note.text.trim()) return
  step.value = 'sending'
  // The form has no answer for Linux and refuses words it does not know, so there the note says it.
  const onLinux = note.system === 'Linux'
  const answers = new URLSearchParams({ 'entry.1925272755': note.kind, 'entry.1291145846': note.text.trim() + (onLinux ? '\n\nLinux' : ''), 'entry.1269211061': onLinux ? '' : note.system })
  if (version.value) answers.set('entry.1534132355', version.value)
  if (note.email.trim()) answers.set('entry.9136434', note.email.trim())
  if (note.stars) answers.set('entry.595691737', String(note.stars))
  try {
    // Google lets no other site read its answer, so only a missing connection shows here. No cookies go along.
    await fetch(`${FORM}/formResponse`, { method: 'POST', mode: 'no-cors', credentials: 'omit', body: answers })
    Object.assign(note, { kind: '', text: '', email: '', stars: 0 })
    step.value = 'sent'
    await nextTick()
    done.value?.focus()
  }
  catch { step.value = 'failed' }
}

const pill = 'flex h-11 cursor-pointer items-center rounded-full bg-secondary px-5 text-[15.5px] has-checked:bg-primary has-checked:font-semibold has-checked:text-primary-foreground has-focus-visible:ring-3 has-focus-visible:ring-ring/50'
const field = 'mt-2.5 block w-full rounded-xl border border-input bg-white px-4 py-3 text-[17px] outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50'
</script>

<template>
  <div class="wrap pt-[72px] pb-[110px]">
    <h1 class="text-[clamp(38px,5vw,62px)]">{{ t('feedback.title') }}</h1>
    <p class="mt-5 max-w-[36em] text-[19px] text-muted-foreground">{{ t('feedback.description') }}</p>

    <div class="mt-12 grid gap-x-20 gap-y-14 md:grid-cols-[minmax(0,620px)_minmax(0,1fr)]">
      <div v-if="step === 'sent'" ref="done" tabindex="-1" role="status" class="outline-none">
        <h2 class="text-[30px]">{{ t('feedback.thanks') }}</h2>
        <p class="mt-2 mb-6 text-muted-foreground">{{ t('feedback.thanksText') }}</p>
        <Button variant="secondary" size="pill-lg" @click="step = 'writing'">{{ t('feedback.another') }}</Button>
      </div>
      <form v-else @submit.prevent="send">
        <fieldset :disabled="step === 'sending'" class="space-y-8">
          <fieldset>
            <legend class="font-semibold">{{ t('feedback.kind') }}</legend>
            <div class="mt-2.5 flex flex-wrap gap-2">
              <label v-for="(answer, id) in kinds" :key="id" :class="pill"><input v-model="note.kind" class="sr-only" type="radio" name="kind" :value="answer" required>{{ t(`feedback.${id}`) }}</label>
            </div>
          </fieldset>
          <label class="block font-semibold">{{ t('feedback.text') }}
            <textarea v-model="note.text" required rows="6" maxlength="5000" :class="field" class="resize-y font-normal" />
          </label>
          <fieldset>
            <legend class="font-semibold">{{ t('feedback.system') }}</legend>
            <div class="mt-2.5 flex flex-wrap gap-2">
              <label v-for="system in systems" :key="system" :class="pill"><input v-model="note.system" class="sr-only" type="radio" name="system" :value="system" required>{{ system }}</label>
            </div>
          </fieldset>
          <fieldset>
            <legend class="font-semibold">{{ t('feedback.rating') }}</legend>
            <div class="mt-1.5 -ml-2 flex">
              <!-- A second click on the same star takes the rating back. -->
              <button v-for="star in 5" :key="star" type="button" :aria-label="t('feedback.stars', star)" :aria-pressed="note.stars === star" class="grid size-11 cursor-pointer place-items-center rounded-full outline-none focus-visible:ring-3 focus-visible:ring-ring/50" :class="star <= note.stars ? 'text-primary' : 'text-input'" @click="note.stars = note.stars === star ? 0 : star">
                <Star class="size-7" :stroke-width="1.75" :fill="star <= note.stars ? 'currentColor' : 'none'" />
              </button>
            </div>
          </fieldset>
          <label class="block font-semibold">{{ t('feedback.email') }}
            <input v-model="note.email" type="email" autocomplete="email" maxlength="200" :class="field" class="font-normal">
          </label>
          <div>
            <p v-if="step === 'failed'" role="alert" class="mb-4 text-destructive">{{ t('feedback.failed') }} <a :href="`${FORM}/viewform`" target="_blank" rel="noopener">{{ t('feedback.direct') }}</a></p>
            <Button type="submit" size="pill-lg">{{ step === 'sending' ? t('feedback.sending') : t('feedback.send') }}</Button>
            <p class="mt-4 max-w-[36em] text-[15px] text-muted-foreground">{{ t('feedback.where') }}<template v-if="version"> {{ t('feedback.along', { version }) }}</template></p>
          </div>
        </fieldset>
      </form>

      <aside class="self-start border-t border-border pt-6 md:border-t-0 md:border-l md:pt-1 md:pl-10">
        <h2 class="text-[22px]">{{ t('feedback.github') }}</h2>
        <p class="mt-2 mb-4 text-[16px] text-muted-foreground">{{ t('feedback.githubText') }}</p>
        <a href="https://github.com/abdillahadam20/Prune/issues/new/choose">{{ t('feedback.issue') }}</a>
      </aside>
    </div>
  </div>
</template>
