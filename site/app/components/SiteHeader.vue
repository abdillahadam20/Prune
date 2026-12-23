<script setup lang="ts">
import { Download, Menu } from '@lucide/vue'
import { Button } from '@/components/ui/button'
import { Sheet, SheetClose, SheetContent, SheetHeader, SheetTitle, SheetTrigger } from '@/components/ui/sheet'

const { locale, t } = useI18n()
const localePath = useLocalePath()
const route = useRoute()

const mark = useAsset('/img/prune-mark.svg')
const home = computed(() => localePath('/'))
const onGuide = computed(() => route.path.startsWith(localePath('/guide')))
const onBlog = computed(() => route.path.startsWith(localePath('/blog')))

// The blog joins the menu by itself, once the first post is written.
const { data: posts } = await useAsyncData(`blog-count-${locale.value}`, () => postList(locale.value))
const hasBlog = computed(() => Boolean(posts.value?.length))

// The links that are hidden in the bar on narrow screens.
const hiddenLinks = computed(() => [
  { key: 'screens', to: { path: home.value, hash: '#screens' } },
  { key: 'safety', to: { path: home.value, hash: '#safety' } },
  { key: 'questions', to: { path: home.value, hash: '#questions' } },
])
</script>

<template>
  <header class="[view-transition-name:header] sticky top-3.5 z-10 px-gutter">
    <div class="mx-auto mt-3.5 flex h-[58px] max-w-[1120px] items-center gap-3 rounded-[29px] bg-muted/[.88] px-2 text-[15.5px] backdrop-blur-lg md:grid md:grid-cols-[1fr_auto_1fr]">
      <NuxtLink class="mr-auto ml-3 flex items-center gap-[9px] justify-self-start text-[19px] font-bold text-foreground no-underline" :to="home">
        <img :src="mark" alt="" class="h-[30px] w-auto">
        Prune
      </NuxtLink>
      <!-- In the middle of the bar, whatever the width of the two sides. -->
      <nav class="flex items-center gap-7 max-md:hidden">
        <NuxtLink
          v-for="link in hiddenLinks"
          :key="link.key"
          class="text-foreground no-underline hover:text-primary"
          :to="link.to"
        >{{ t(`nav.${link.key}`) }}</NuxtLink>
        <NuxtLink
          class="no-underline hover:text-primary"
          :class="onGuide ? 'font-semibold text-primary' : 'text-foreground'"
          :to="localePath('/guide')"
          :aria-current="onGuide ? 'page' : undefined"
        >{{ t('nav.guide') }}</NuxtLink>
        <NuxtLink
          v-if="hasBlog"
          class="no-underline hover:text-primary"
          :class="onBlog ? 'font-semibold text-primary' : 'text-foreground'"
          :to="localePath('/blog')"
          :aria-current="onBlog ? 'page' : undefined"
        >{{ t('nav.blog') }}</NuxtLink>
      </nav>

      <div class="flex items-center gap-2 justify-self-end">
        <LanguageSwitch class="max-md:hidden" />
        <Button as-child size="pill" variant="outline" class="hidden md:inline-flex">
          <a class="gap-2 text-foreground no-underline" href="https://github.com/abdillahadam20/Prune"><SystemMark system="github" class="size-[18px]" /><span class="max-[1100px]:sr-only">{{ t('nav.github') }}</span></a>
        </Button>
        <!-- As wide in both languages, so the language switch stays under the pointer. -->
        <Button as-child size="pill" class="md:min-w-[148px]">
          <NuxtLink :to="{ path: home, hash: '#download' }" class="text-primary-foreground no-underline"><Download class="size-[18px]" aria-hidden="true" />{{ t('nav.download') }}</NuxtLink>
        </Button>
      </div>

      <Sheet>
        <template #default>
          <SheetTrigger as-child>
            <Button variant="ghost" size="icon-sm" class="rounded-full text-foreground md:hidden" :aria-label="t('nav.menu')">
              <Menu class="size-5" />
            </Button>
          </SheetTrigger>
          <SheetContent side="right" class="w-3/4 gap-0 p-6">
            <SheetHeader class="p-0">
              <SheetTitle>{{ t('nav.menu') }}</SheetTitle>
            </SheetHeader>
            <nav class="mt-6 grid gap-1 text-[17px]">
              <SheetClose v-for="link in hiddenLinks" :key="link.key" as-child>
                <NuxtLink class="rounded-lg px-3 py-2.5 text-foreground no-underline hover:bg-muted" :to="link.to">{{ t(`nav.${link.key}`) }}</NuxtLink>
              </SheetClose>
              <SheetClose as-child>
                <NuxtLink class="rounded-lg px-3 py-2.5 text-foreground no-underline hover:bg-muted" :to="localePath('/guide')">{{ t('nav.guide') }}</NuxtLink>
              </SheetClose>
              <SheetClose v-if="hasBlog" as-child>
                <NuxtLink class="rounded-lg px-3 py-2.5 text-foreground no-underline hover:bg-muted" :to="localePath('/blog')">{{ t('nav.blog') }}</NuxtLink>
              </SheetClose>
              <SheetClose as-child>
                <a class="flex items-center gap-2.5 rounded-lg px-3 py-2.5 text-foreground no-underline hover:bg-muted" href="https://github.com/abdillahadam20/Prune"><SystemMark system="github" class="size-5" />{{ t('nav.github') }}</a>
              </SheetClose>
            </nav>
            <LanguageSwitch class="mt-5 ml-3 self-start" />
          </SheetContent>
        </template>
      </Sheet>
    </div>
  </header>
</template>
