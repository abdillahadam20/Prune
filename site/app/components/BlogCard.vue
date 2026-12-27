<script setup lang="ts">
defineProps<{ post: { path: string, title: string, description: string, date: string, tags: string[] }, isLead?: boolean }>()
const { locale, t } = useI18n()
const localePath = useLocalePath()
</script>

<template>
  <NuxtLink class="group block text-foreground no-underline" :class="isLead && 'grid items-center gap-x-12 gap-y-6 md:grid-cols-[1.25fr_1fr]'" :to="localePath(post.path)">
    <div class="aspect-[8/5] overflow-hidden" :class="isLead ? 'rounded-[28px]' : 'rounded-[20px]'">
      <BlogCover :name="post.path.split('/').pop()!" class="transition-transform duration-300 group-hover:scale-[1.03]" />
    </div>
    <div :class="!isLead && 'mt-5'">
      <h2 class="group-hover:text-primary" :class="isLead ? 'text-[clamp(28px,3.4vw,42px)]' : 'text-[23px] leading-[1.15]'">{{ post.title }}</h2>
      <p class="text-muted-foreground" :class="isLead ? 'mt-4 text-[18px]' : 'mt-2.5 text-[16px]'">{{ post.description }}</p>
      <p class="mt-3 text-[14.5px] text-muted-foreground"><time :datetime="post.date">{{ formatDate(post.date, locale) }}</time> · {{ post.tags.map(tag => t(`blog.tags.${tag}`)).join(', ') }}</p>
    </div>
  </NuxtLink>
</template>
