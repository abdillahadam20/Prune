<script setup lang="ts">
import { Minus, Plus } from '@lucide/vue'
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from '@/components/ui/accordion'

const { t } = useI18n()
const localePath = useLocalePath()
const guideInstall = computed(() => `${localePath('/guide')}#install`)

const questions = ['notDeveloper', 'finished', 'undo', 'warning', 'finishedYet']
const trigger = 'group px-0 py-[22px] text-[19px] font-semibold hover:no-underline'
const answer = 'max-w-[60ch] pb-6 text-[17px] text-muted-foreground data-[state=closed]:hidden'
</script>

<template>
  <section id="questions" class="mx-auto max-w-[780px] px-gutter py-[110px]">
    <h2 class="mb-11 text-center text-[clamp(36px,5vw,64px)]">{{ t('faq.title') }}</h2>
    <Accordion type="multiple" :default-value="['notDeveloper']">
      <AccordionItem v-for="key in questions" :key="key" :value="key" class="border-t border-b-0 border-border last:border-b">
        <AccordionTrigger :class="trigger">
          {{ t(`faq.${key}.question`) }}
          <template #icon>
            <Plus class="size-[26px] shrink-0 text-primary group-data-[state=open]:hidden" />
            <Minus class="hidden size-[26px] shrink-0 text-primary group-data-[state=open]:block" />
          </template>
        </AccordionTrigger>
        <AccordionContent force-mount :class="answer">
          <template v-if="key === 'warning'">
            {{ t('faq.warning.answerBefore') }}<NuxtLink :to="guideInstall">{{ t('faq.warning.link') }}</NuxtLink>{{ t('faq.warning.answerAfter') }}
          </template>
          <template v-else>{{ t(`faq.${key}.answer`) }}</template>
        </AccordionContent>
      </AccordionItem>
    </Accordion>
  </section>
</template>
