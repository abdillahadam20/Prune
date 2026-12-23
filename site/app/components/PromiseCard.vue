<script setup lang="ts">
// One promise: a heading and a line of text beside the piece of the app that keeps it.
defineProps<{ reverse?: boolean }>()
</script>

<template>
  <article class="mt-[88px] grid grid-cols-2 items-center gap-[72px] max-md:mt-16 max-md:grid-cols-1 max-md:gap-7">
    <div :class="reverse ? 'md:order-2' : ''">
      <h3 class="text-[clamp(28px,3vw,38px)]"><slot name="title" /></h3>
      <p class="mt-4 max-w-[27em] text-[18px] text-muted-foreground"><slot name="text" /></p>
    </div>
    <div class="grid min-h-[330px] place-items-center rounded-[28px] bg-muted bg-dots px-6 py-8 [&>*]:w-full max-md:min-h-0">
      <slot name="picture" />
    </div>
  </article>
</template>
