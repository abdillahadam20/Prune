<script setup lang="ts">
/** A topic of the blog. Opens the list with only its posts; without one, all of them. */
defineProps<{ tag?: string, isOn?: boolean }>()
const { t } = useI18n()
const localePath = useLocalePath()
</script>

<template>
  <NuxtLink
    class="inline-flex h-9 items-center rounded-full px-4 text-[14.5px] font-medium no-underline"
    :class="isOn ? 'bg-foreground text-background' : 'bg-muted text-foreground hover:bg-accent'"
    :aria-current="isOn ? 'true' : undefined"
    :to="{ path: localePath('/blog'), query: tag ? { tag } : {} }"
  >{{ t(tag ? `blog.tags.${tag}` : 'blog.allTopics') }}</NuxtLink>
</template>
