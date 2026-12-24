<script setup lang="ts">
const { locale, t } = useI18n()
const bare = useBarePath()
const localePath = useLocalePath()
const home = useAbsolute('/')

const { data: post } = await useAsyncData(`post-${locale.value}-${bare.value}`, () => postPage(locale.value, bare.value))
if (!post.value) throw createError({ statusCode: 404, statusMessage: 'Not found', fatal: true })

const url = usePageUrl()
const picture = useAbsolute(post.value.image ?? `/og/${locale.value}.png`)

usePageSeo({
  title: `${post.value.title} | Prune blog`,
  description: post.value.description,
  image: post.value.image,
  type: 'article',
})

useJsonLd(() => ({
  '@context': 'https://schema.org',
  '@type': 'BlogPosting',
  headline: post.value?.title,
  description: post.value?.description,
  datePublished: post.value?.date,
  url: url.value,
  image: picture,
  inLanguage: locale.value,
  mainEntityOfPage: url.value,
  author: { '@type': 'Organization', name: 'Prune', url: home },
  publisher: { '@type': 'Organization', name: 'Prune', url: home },
}))
</script>

<template>
  <article v-if="post" class="wrap pt-[72px] pb-[110px]">
    <div class="max-w-[780px]">
      <time class="block text-[15px] text-muted-foreground" :datetime="post.date">{{ formatDate(post.date, locale) }}</time>
      <h1 class="mt-2 text-[clamp(38px,5vw,62px)]">{{ post.title }}</h1>
      <div class="doc mt-9"><ContentRenderer :value="post" /></div>
      <NuxtLink class="mt-16 inline-block text-[15.5px] no-underline" :to="localePath('/blog')">{{ t('blog.all') }}</NuxtLink>
    </div>
  </article>
</template>
