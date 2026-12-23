<script setup lang="ts">
// The marks of the systems Prune has downloads for. Decorative: the name is text.
defineProps<{ system: 'mac' | 'windows' | 'linux' }>()
</script>

<template>
  <svg
    v-if="system === 'mac'"
    viewBox="3 2 19 21"
    aria-hidden="true"
    class="shrink-0 fill-current"
  >
    <path d="M16.4 12.6c0-2 1.6-2.9 1.7-3-.9-1.4-2.4-1.6-3.2-1.6-1.4-.1-2.7.8-3.4.8-.7 0-1.8-.8-2.9-.8-1.5 0-3.2 1.2-4 3-1.5 2.7-.4 6.7 1.1 8.9.8 1.1 1.6 2.3 2.8 2.3 1.1 0 1.5-.7 2.9-.7 1.4 0 1.7.7 2.9.7 1.2 0 2-1.1 2.8-2.2.9-1.3 1.2-2.5 1.2-2.6-.1 0-2.3-.9-2.3-3.3Z" />
    <path d="M14.5 6.8c.6-.8.9-1.8.8-2.8-.9 0-2 .6-2.7 1.4-.6.7-1 1.7-.9 2.7 1 .1 2.1-.5 2.8-1.3Z" />
  </svg>
  <svg
    v-else-if="system === 'windows'"
    viewBox="0 0 24 24"
    aria-hidden="true"
    class="shrink-0 fill-current"
  >
    <path d="M3 5.3 10.7 4.2v7.4H3Zm8.8-1.4L21 2.6v9h-9.2ZM3 12.7h7.7v7.3L3 18.7Zm8.8 0H21v9l-9.2-1.3Z" />
  </svg>
  <svg
    v-else
    viewBox="0 0 24 24"
    aria-hidden="true"
    class="shrink-0 fill-current"
  >
    <path
      fill-rule="evenodd"
      d="M12 2.3c-2 0-3.5 1.7-3.5 3.9 0 1 .2 1.9.2 2.5-1 1.3-1.7 2.9-2.3 4.4-.6 1.5-1.5 2.7-1.9 4-.5 1.6.2 3.2 1.7 4 1.7 1 3.9 1.4 5.8 1.4s4.1-.4 5.8-1.4c1.5-.8 2.2-2.4 1.7-4-.4-1.3-1.3-2.5-1.9-4-.6-1.5-1.3-3.1-2.3-4.4 0-.6.2-1.5.2-2.5 0-2.2-1.5-3.9-3.5-3.9Zm-1.3 4.2a.95.95 0 1 1 0 1.9.95.95 0 0 1 0-1.9Zm2.6 0a.95.95 0 1 1 0 1.9.95.95 0 0 1 0-1.9Zm-.4 3.6.9 1.3-.9 1.3-.9-1.3Zm.1 4.2c1.6 0 2.7 1.1 2.7 2.6 0 2.2-1.2 3.9-2.7 3.9s-2.7-1.7-2.7-3.9c0-1.5 1.1-2.6 2.7-2.6Z"
    />
  </svg>
</template>
