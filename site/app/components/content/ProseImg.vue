<script setup lang="ts">
const props = defineProps<{
  src?: string
  alt?: string
  width?: string | number
  height?: string | number
  loading?: 'lazy' | 'eager'
}>()

// Local pictures go through the base folder, so /Prune/ works too. Remote ones stay as they are.
const source = computed(() =>
  props.src && !/^[a-z][a-z0-9+.-]*:/i.test(props.src) ? useAsset(props.src) : props.src,
)
</script>

<template>
  <img
    :src="source"
    :alt="alt ?? ''"
    :width="width"
    :height="height"
    :loading="loading ?? 'lazy'"
    decoding="async"
  >
</template>
