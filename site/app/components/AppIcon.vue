<script setup lang="ts">
// The few small drawings the app's screens use, in one place.
defineProps<{ name: 'branch' | 'folder' | 'trash' | 'lock' | 'lockNode' | 'check' }>()
</script>

<template>
  <svg v-if="name === 'branch'" viewBox="0 0 24 24" aria-hidden="true" class="fill-none stroke-current stroke-2 [stroke-linecap:round] [stroke-linejoin:round]"><path d="M12 21V4M12 14c0-4 6-3 6-8M6 7c0 5 6 3 6 9" /></svg>
  <svg v-else-if="name === 'folder'" viewBox="0 0 24 24" aria-hidden="true" class="fill-none stroke-current stroke-2 [stroke-linecap:round] [stroke-linejoin:round]"><path d="M3 7a2 2 0 012-2h4l2 2h8a2 2 0 012 2v8a2 2 0 01-2 2H5a2 2 0 01-2-2z" /></svg>
  <svg v-else-if="name === 'trash'" viewBox="0 0 24 24" aria-hidden="true" class="fill-none stroke-current stroke-2 [stroke-linecap:round] [stroke-linejoin:round]"><path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v5M14 11v5" /></svg>
  <svg v-else-if="name === 'lock'" viewBox="0 0 24 24" aria-hidden="true" class="fill-none stroke-current stroke-2 [stroke-linecap:round] [stroke-linejoin:round]"><path d="M5 11h14v9H5zM8 11V8a4 4 0 018 0v3" /></svg>
  <svg v-else-if="name === 'lockNode'" viewBox="0 0 18 20" aria-hidden="true" class="w-[18px] fill-none stroke-muted-foreground stroke-2 [stroke-linecap:round]"><path d="M3 9h12v9H3zM5.500 9V6a3.500 3.500 0 017 0v3" /></svg>
  <svg v-else viewBox="0 0 16 16" aria-hidden="true" class="fill-none stroke-current stroke-[3] [stroke-linecap:round] [stroke-linejoin:round]"><path d="M3 8.500l3.300 3.300L13 5" /></svg>
</template>
