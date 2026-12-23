<script setup lang="ts">
const { locale, t } = useI18n()
const localePath = useLocalePath()

const { data: posts } = await useAsyncData(`blog-list-${locale.value}`, () => postList(locale.value))
const empty = computed(() => !posts.value?.length)

// Out of search engines while there is nothing to read.
usePageSeo({ title: t('blog.title'), description: t('blog.description'), noindex: empty.value })
</script>

<template>
  <div class="wrap pt-[72px] pb-[110px]">
    <h1 class="text-[clamp(38px,5vw,62px)]">{{ t('blog.title') }}</h1>
    <p v-if="empty" class="mt-7 text-[19px] text-muted-foreground">{{ t('blog.empty') }}</p>
    <ul v-else class="mt-14 grid gap-10">
      <li v-for="post in posts" :key="post.path">
        <NuxtLink class="block no-underline" :to="localePath(post.path)">
          <time class="block text-[15px] text-muted-foreground" :datetime="post.date">{{ formatDate(post.date, locale) }}</time>
          <h2 class="mt-1.5 text-[26px] text-foreground">{{ post.title }}</h2>
          <p class="mt-2 max-w-[60ch] text-muted-foreground">{{ post.description }}</p>
        </NuxtLink>
      </li>
    </ul>
  </div>
</template>
