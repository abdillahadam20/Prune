<script setup lang="ts">
/** Dressed up as a Christmas tree. */
defineProps<{ isTree?: boolean }>()
</script>

<template>
  <svg viewBox="605 367 791 1198" aria-hidden="true" class="overflow-visible">
    <g fill="none" stroke="var(--color-logo)" stroke-width="80" stroke-linejoin="round">
      <path d="M965 495V1545" /><path d="M965 1165C965 1090 1000 1027 1050 977L1268 760" />
      <path d="M665 885C665 960 700 1022 745 1072L880 1207C925 1255 965 1320 965 1400" />
    </g>
    <circle cx="1268" cy="760" r="108" :fill="isTree ? '#d93a3f' : 'var(--color-logo)'" />
    <path v-if="isTree" d="M965 175L1039 393L1269 396L1084 534L1153 754L965 621L777 754L846 534L661 396L891 393Z" fill="#f2b63c" />
    <circle v-else cx="965" cy="495" r="108" fill="#2E8B57" />
  </svg>
</template>
