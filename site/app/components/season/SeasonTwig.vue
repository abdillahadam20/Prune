<script setup lang="ts">
// Prune's twig as a little tree. The tip carries the colour. It sways a little; --at keeps two trees from moving as one.
defineProps<{ tip: string }>()
</script>

<template>
  <svg viewBox="605 367 791 1198" fill="none" stroke="var(--color-gone)" stroke-width="80" stroke-linejoin="round" class="sway" aria-hidden="true">
    <path d="M965 495V1565M965 1165C965 1090 1000 1027 1050 977L1268 760M665 885C665 960 700 1022 745 1072L880 1207C925 1255 965 1320 965 1400" />
    <circle cx="1268" cy="760" r="108" fill="var(--color-gone)" stroke="none" />
    <circle cx="965" cy="495" r="108" :fill="tip" stroke="none" />
  </svg>
</template>

<style scoped>
.sway { transform-origin: 46% 100%; animation: sway 3.6s var(--at, 0s) ease-in-out infinite alternate; }
@keyframes sway {
  from { transform: rotate(-2.2deg); }
  to { transform: rotate(2.2deg); }
}
@media (prefers-reduced-motion: reduce) {
  .sway { animation: none; }
}
</style>
