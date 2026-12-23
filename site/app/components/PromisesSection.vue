<script setup lang="ts">
const { t } = useI18n()
const icon = useAsset('/img/prune-icon.svg')
</script>

<template>
  <section id="safety" class="wrap pt-[130px] pb-10 max-md:pt-[90px]">
    <h2 class="text-center text-[clamp(36px,5vw,64px)]">{{ t('promises.title') }}</h2>

    <PromiseCard>
      <template #title>{{ t('promises.asks.title') }}</template>
      <template #text>{{ t('promises.asks.text') }}</template>
      <template #picture>
        <div class="max-w-[340px] rounded-[18px] bg-white p-6 text-[14.5px] shadow-[0_24px_50px_-24px] shadow-foreground/45">
          <img :src="icon" alt="" class="mb-3.5 w-[52px]">
          <b class="block text-[17px]">{{ t('promises.asks.dialogTitle') }}</b>
          <p class="mt-2 text-[14.5px]">{{ t('promises.asks.dialogWhat') }}</p>
          <p class="mt-2 text-[14.5px]">{{ t('promises.asks.dialogWarn') }}</p>
          <div class="mt-5 grid grid-cols-2 gap-2">
            <span class="grid h-9 place-items-center rounded-[9px] bg-soft font-[550]">{{ t('promises.asks.cancel') }}</span>
            <span class="grid h-9 place-items-center rounded-[9px] bg-soft font-[550] text-destructive">{{ t('promises.asks.confirm') }}</span>
          </div>
        </div>
      </template>
    </PromiseCard>

    <PromiseCard reverse>
      <template #title>{{ t('promises.keeps.title') }}</template>
      <template #text>{{ t('promises.keeps.text') }}</template>
      <template #picture>
        <div class="grid max-w-[400px] gap-3">
          <PromiseRow tone="amber" icon="lock" :label="t('promises.keeps.coupon.label')" :note="t('promises.keeps.coupon.note')" />
          <PromiseRow tone="blue" icon="branch" :label="t('promises.keeps.checkout.label')" :note="t('promises.keeps.checkout.note')" />
          <PromiseRow tone="blue" icon="branch" :label="t('promises.keeps.dark.label')" :note="t('promises.keeps.dark.note')" />
        </div>
      </template>
    </PromiseCard>

    <PromiseCard>
      <template #title>{{ t('promises.local.title') }}</template>
      <template #text>{{ t('promises.local.text') }}</template>
      <template #picture>
        <div class="max-w-[380px] text-center">
          <OfflineGraphic class="mx-auto mb-3.5 block" />
          <b>{{ t('promises.local.picture') }}</b>
        </div>
      </template>
    </PromiseCard>
  </section>
</template>
