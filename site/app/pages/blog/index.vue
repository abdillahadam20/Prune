<script setup lang="ts">
const { locale, t } = useI18n()

const { data: posts } = await useAsyncData(`blog-list-${locale.value}`, () => postList(locale.value))
const empty = computed(() => !posts.value?.length)
// The one marked `lead` is shown large, or else the newest.
const lead = computed(() => posts.value?.find(post => post.lead) ?? posts.value?.[0])
const others = computed(() => posts.value?.filter(post => post !== lead.value) ?? [])

// Out of search engines while there is nothing to read.
usePageSeo({ title: t('blog.metaTitle'), description: t('blog.description'), noindex: empty.value })
</script>

<template>
  <div class="wrap pt-[72px] pb-[110px]">
    <h1 class="text-[clamp(38px,5vw,62px)]">{{ t('blog.title') }}</h1>
    <p v-if="empty" class="mt-7 text-[19px] text-muted-foreground">{{ t('blog.empty') }}</p>
    <template v-else>
      <p class="mt-4 max-w-[34em] text-[19px] text-muted-foreground">{{ t('blog.description') }}</p>
      <BlogCard v-if="lead" class="mt-12" :post="lead" is-lead />
      <ul class="mt-16 grid gap-x-8 gap-y-14 sm:grid-cols-2 md:grid-cols-3">
        <li v-for="post in others" :key="post.path"><BlogCard :post="post" /></li>
      </ul>
    </template>
  </div>
</template>
