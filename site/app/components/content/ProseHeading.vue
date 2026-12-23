<script setup lang="ts">
defineProps<{ id?: string, level: 2 | 3 }>()
const { t } = useI18n()
</script>

<template>
  <component :is="`h${level}`" :id="id" class="group">
    <slot />
    <a
      v-if="id"
      :href="`#${id}`"
      :aria-label="t('guide.anchor')"
      class="ml-2 align-middle text-[0.5em] font-semibold text-muted-foreground no-underline opacity-0 group-hover:opacity-100 group-focus-within:opacity-100"
    >#</a>
  </component>
</template>
