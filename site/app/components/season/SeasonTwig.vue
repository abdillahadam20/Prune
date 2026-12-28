<script setup lang="ts">
// Prune's twig as a little tree. The tip carries the colour.
defineProps<{ tip: string }>()
</script>

<template>
  <svg viewBox="605 367 791 1198" fill="none" stroke="var(--color-gone)" stroke-width="80" stroke-linejoin="round" aria-hidden="true">
    <path d="M965 495V1565M965 1165C965 1090 1000 1027 1050 977L1268 760M665 885C665 960 700 1022 745 1072L880 1207C925 1255 965 1320 965 1400" />
    <circle cx="1268" cy="760" r="108" fill="var(--color-gone)" stroke="none" />
    <circle cx="965" cy="495" r="108" :fill="tip" stroke="none" />
  </svg>
</template>
