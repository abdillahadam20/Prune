<script setup lang="ts">
const { t } = useI18n()
const { isAsking, start, choose } = useAnalytics()
onMounted(start)
</script>

<template>
  <section v-if="isAsking" aria-labelledby="analytics-title"
    class="fixed inset-x-4 bottom-4 z-40 rounded-2xl border border-border bg-background p-5 shadow-lg sm:right-auto sm:bottom-6 sm:left-6 sm:w-[310px] sm:p-6">
    <h2 id="analytics-title" class="text-[18px] tracking-normal">{{ t('analytics.title') }}</h2>
    <p class="mt-2 text-[15px] text-muted-foreground">{{ t('analytics.text') }}</p>
    <!-- Both look the same, so neither answer is pushed. -->
    <div class="mt-4 flex gap-2 text-[15px] font-semibold sm:mt-5 sm:flex-col">
      <button type="button" class="h-11 flex-1 cursor-pointer rounded-xl bg-secondary px-4 hover:bg-quiet-hover sm:flex-none" @click="choose('yes')">{{ t('analytics.yes') }}</button>
      <button type="button" class="h-11 flex-1 cursor-pointer rounded-xl bg-secondary px-4 hover:bg-quiet-hover sm:flex-none" @click="choose('no')">{{ t('analytics.no') }}</button>
    </div>
  </section>
</template>
