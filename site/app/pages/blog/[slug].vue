<script setup lang="ts">
const { locale, t } = useI18n()
const bare = useBarePath()
const localePath = useLocalePath()
const home = useAbsolute('/')

const { data: post } = await useAsyncData(`post-${locale.value}-${bare.value}`, () => postPage(locale.value, bare.value))
if (!post.value) throw createError({ statusCode: 404, statusMessage: 'Not found', fatal: true })

const { data: others } = await useAsyncData(`more-${locale.value}-${bare.value}`, async () => (await postList(locale.value)).filter(one => one.path !== bare.value).slice(0, 3))

const url = usePageUrl()
const picture = useAbsolute(post.value.image ?? `/og/${locale.value}.png`)

usePageSeo({
  title: `${post.value.title} | Prune`,
  description: post.value.description,
  image: post.value.image,
  type: 'article',
})

const blog = useAbsolute(localePath('/blog'))
useJsonLd(() => ({ '@context': 'https://schema.org', '@graph': [{
  '@type': 'BlogPosting',
  headline: post.value?.title,
  description: post.value?.description,
  datePublished: post.value?.date,
  dateModified: post.value?.updated ?? post.value?.date,
  keywords: post.value?.tags.map(tag => t(`blog.tags.${tag}`)),
  url: url.value,
  image: picture,
  inLanguage: locale.value,
  mainEntityOfPage: url.value,
  author: { '@type': 'Person', ...MAKER },
  publisher: { '@type': 'Organization', name: 'Prune', url: home },
}, {
  '@type': 'BreadcrumbList',
  itemListElement: [
    { '@type': 'ListItem', position: 1, name: t('breadcrumb.home'), item: home },
    { '@type': 'ListItem', position: 2, name: t('nav.blog'), item: blog },
    { '@type': 'ListItem', position: 3, name: post.value?.title, item: url.value },
  ],
}] }))
</script>

<template>
  <article v-if="post" class="wrap pt-[72px] pb-[110px]">
    <div class="max-w-[780px]">
      <p class="text-[15px] text-muted-foreground">
        <i18n-t keypath="blog.by" scope="global"><template #name><a :href="MAKER.url">{{ MAKER.name }}</a></template></i18n-t>
        · <time :datetime="post.date">{{ formatDate(post.date, locale) }}</time>
        <template v-if="post.updated">, <i18n-t keypath="blog.updated" scope="global"><template #date><time :datetime="post.updated">{{ formatDate(post.updated, locale) }}</time></template></i18n-t></template>
      </p>
      <h1 class="mt-2 text-[clamp(38px,5vw,62px)]">{{ post.title }}</h1>
      <div class="mt-9 aspect-[2/1] overflow-hidden rounded-[28px] max-sm:rounded-[18px]"><BlogCover :name="bare.split('/').pop()!" /></div>
      <div class="doc mt-9"><ContentRenderer :value="post" /></div>
      <nav class="mt-12 flex flex-wrap gap-2" :aria-label="t('blog.topics')"><BlogTag v-for="tag in post.tags" :key="tag" :tag="tag" /></nav>
    </div>
    <section v-if="others?.length" class="mt-24">
      <div class="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-2">
        <h2 class="text-[32px]">{{ t('blog.more') }}</h2>
        <NuxtLink class="no-underline" :to="localePath('/blog')">{{ t('blog.all') }}</NuxtLink>
      </div>
      <ul class="mt-8 grid gap-x-8 gap-y-14 sm:grid-cols-2 md:grid-cols-3">
        <li v-for="one in others" :key="one.path"><BlogCard :post="one" /></li>
      </ul>
    </section>
  </article>
</template>
