<script setup lang="ts">
import { Menu } from '@lucide/vue'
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
  <header class="sticky top-3.5 z-10 px-gutter">
    <div class="mx-auto mt-3.5 flex h-[58px] max-w-[1120px] items-center gap-4 rounded-[29px] bg-muted/[.88] pr-2 pl-5 text-[15.5px] backdrop-blur-lg sm:gap-7">
      <NuxtLink class="mr-auto flex items-center gap-[9px] text-[19px] font-bold text-foreground no-underline" :to="home">
        <img :src="mark" alt="" class="h-[30px] w-auto">
        Prune
      </NuxtLink>
      <NuxtLink
        v-for="link in hiddenLinks"
        :key="link.key"
        class="hidden text-foreground no-underline hover:text-primary md:inline"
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

      <div class="flex items-center gap-2">
        <Button as-child size="pill" variant="outline" class="hidden md:inline-flex">
          <a class="gap-2 text-foreground no-underline" href="https://github.com/abdillahadam20/Prune"><SystemMark system="github" class="size-[18px]" />{{ t('nav.github') }}</a>
        </Button>
        <Button as-child size="pill">
          <NuxtLink :to="{ path: home, hash: '#download' }" class="text-primary-foreground no-underline">{{ t('nav.download') }}</NuxtLink>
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
          </SheetContent>
        </template>
      </Sheet>
    </div>
  </header>
</template>
