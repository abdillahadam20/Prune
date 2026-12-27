<script setup lang="ts">
const { locale, t } = useI18n()

const { data: posts } = await useAsyncData(`blog-list-${locale.value}`, () => postList(locale.value))
const empty = computed(() => !posts.value?.length)
// The one marked `lead` is shown large, or else the newest.
const lead = computed(() => posts.value?.find(post => post.lead) ?? posts.value?.[0])
const others = computed(() => posts.value?.filter(post => post !== lead.value) ?? [])

// A topic is a filter and not a page of its own: with a few posts each, those would be thin copies of this one.
const tags = computed(() => [...new Set(posts.value?.flatMap(post => post.tags))])
const route = useRoute()
// The page is made before anyone asks for a topic, so the address is read once it is open.
const isOpen = ref(false)
onMounted(() => { isOpen.value = true })
const tag = computed(() => isOpen.value ? tags.value.find(one => one === route.query.tag) : undefined)
const tagged = computed(() => posts.value?.filter(post => tag.value && post.tags.includes(tag.value)) ?? [])

// Out of search engines while there is nothing to read.
usePageSeo({ title: t('blog.metaTitle'), description: t('blog.description'), noindex: empty.value })
</script>

<template>
  <div class="wrap pt-[72px] pb-[110px]">
    <h1 class="text-[clamp(38px,5vw,62px)]">{{ t('blog.title') }}</h1>
    <p v-if="empty" class="mt-7 text-[19px] text-muted-foreground">{{ t('blog.empty') }}</p>
    <template v-else>
      <p class="mt-4 max-w-[34em] text-[19px] text-muted-foreground">{{ t('blog.description') }}</p>
      <nav class="mt-8 flex flex-wrap gap-2" :aria-label="t('blog.topics')">
        <BlogTag :is-on="!tag" />
        <BlogTag v-for="one in tags" :key="one" :tag="one" :is-on="one === tag" />
      </nav>
      <BlogCard v-if="lead && !tag" class="mt-12" :post="lead" is-lead />
      <ul class="grid gap-x-8 gap-y-14 sm:grid-cols-2 md:grid-cols-3" :class="tag ? 'mt-12' : 'mt-16'">
        <li v-for="post in tag ? tagged : others" :key="post.path"><BlogCard :post="post" /></li>
      </ul>
    </template>
  </div>
</template>
