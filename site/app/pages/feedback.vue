<script setup lang="ts">
import { Button } from '@/components/ui/button'

const { locale, t } = useI18n()
const route = useRoute()
const isOpen = ref(false)

usePageSeo({ title: t('feedback.title'), description: t('feedback.description') })

const FORM = 'https://docs.google.com/forms/d/e/1FAIpQLSeiCjphQ3PvhQBpupQNojXpanr-UsBQFsMjjErON3kW-cLNGA/viewform'

/** The app opens this page with its system and version, so those two are filled in already. */
const form = computed(() => {
  const answers = new URLSearchParams({ usp: 'pp_url', hl: locale.value })
  const { system, version } = route.query
  if (system === 'Mac' || system === 'Windows') answers.set('entry.1269211061', system)
  if (typeof version === 'string' && /^\d+\.\d+\.\d+$/.test(version)) answers.set('entry.1534132355', version)
  return `${FORM}?${answers}`
})
</script>

<template>
  <div class="wrap pt-[72px] pb-[110px]">
    <h1 class="text-[clamp(38px,5vw,62px)]">{{ t('feedback.title') }}</h1>
    <p class="mt-5 max-w-[36em] text-[19px] text-muted-foreground">{{ t('feedback.description') }}</p>

    <div class="mt-12 grid gap-x-14 gap-y-10 border-t border-border pt-9 md:grid-cols-2">
      <section>
        <h2 class="text-[26px]">{{ t('feedback.form') }}</h2>
        <p class="mt-2 mb-5 max-w-[30em] text-muted-foreground">{{ t('feedback.formText') }}</p>
        <Button size="pill-lg" :aria-expanded="isOpen" @click="isOpen = !isOpen">{{ isOpen ? t('feedback.close') : t('feedback.open') }}</Button>
      </section>
      <section>
        <h2 class="text-[26px]">{{ t('feedback.github') }}</h2>
        <p class="mt-2 mb-5 max-w-[30em] text-muted-foreground">{{ t('feedback.githubText') }}</p>
        <Button as-child variant="secondary" size="pill-lg">
          <a class="no-underline" href="https://github.com/abdillahadam20/Prune/issues/new/choose">{{ t('feedback.issue') }}</a>
        </Button>
      </section>
    </div>

    <!-- Nothing is asked of Google before the click. -->
    <div v-if="isOpen" class="mt-10">
      <iframe :src="`${form}&embedded=true`" :title="t('feedback.frame')" class="h-[1420px] w-full rounded-2xl border border-border bg-white" />
      <p class="mt-3 text-[15px]"><a :href="form" target="_blank" rel="noopener">{{ t('feedback.tab') }}</a></p>
    </div>
    <p class="mt-10 text-[15px] text-muted-foreground">{{ t('feedback.private') }}</p>
  </div>
</template>
