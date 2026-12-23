<script setup lang="ts">
const { t } = useI18n()
const { isAsking, start, choose } = useAnalytics()
onMounted(start)
</script>

<template>
  <section v-if="isAsking" :aria-label="t('analytics.label')"
    class="fixed inset-x-4 bottom-4 z-40 mx-auto flex max-w-[620px] flex-wrap items-center gap-x-5 gap-y-3 rounded-2xl border border-border bg-background px-5 py-4 text-[15px] shadow-lg">
    <p class="min-w-[240px] flex-1">{{ t('analytics.text') }}</p>
    <div class="flex gap-2">
      <button type="button" class="h-10 cursor-pointer rounded-full bg-secondary px-4 font-semibold hover:bg-quiet-hover" @click="choose('no')">{{ t('analytics.no') }}</button>
      <button type="button" class="h-10 cursor-pointer rounded-full bg-secondary px-4 font-semibold hover:bg-quiet-hover" @click="choose('yes')">{{ t('analytics.yes') }}</button>
    </div>
  </section>
</template>
