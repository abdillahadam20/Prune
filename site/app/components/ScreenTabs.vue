<script setup lang="ts">
// The screens tab strip: one picture and one line of text per screen.
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs'

const { t, locale } = useI18n()

const screens = ['overview', 'clean', 'optimize', 'uninstall', 'disk', 'work', 'git'] as const
type Screen = (typeof screens)[number]

// Kept when the language changes.
const active = useState<Screen>('screen', () => 'overview')
const images = Object.fromEntries(screens.map(name => [name, useAsset(`/img/${locale.value}/screen-${name}.webp`)])) as Record<Screen, string>

const label = (name: Screen) => t(`screens.tabs.${name}.label`)

// The other pictures come once the tabs are on screen, so opening the page does not wait for them.
const section = useTemplateRef('section')
onMounted(() => {
  const watcher = new IntersectionObserver(([entry]) => {
    if (!entry?.isIntersecting) return
    watcher.disconnect()
    screens.forEach(name => { new Image().src = images[name] })
  })
  if (section.value) watcher.observe(section.value)
  onBeforeUnmount(() => watcher.disconnect())
})
</script>

<template>
  <section id="screens" ref="section" class="mx-auto max-w-[1344px] overflow-hidden rounded-[32px] bg-night bg-dots-night px-gutter pt-[84px] text-center text-white max-sm:rounded-3xl max-sm:pt-[60px]">
    <h2 class="text-[clamp(36px,5vw,64px)]">{{ t('screens.title') }}</h2>
    <Tabs v-model="active" :aria-label="t('screens.tablist')" class="mt-9 gap-0">
      <TabsList class="flex h-auto w-full flex-wrap justify-center gap-1.5 bg-transparent p-0">
        <TabsTrigger
          v-for="name in screens"
          :key="name"
          :value="name"
          class="h-auto min-h-11 flex-none rounded-[22px] border-0 bg-night-soft px-5 text-[17px] font-[550] text-white! transition-none hover:bg-night-hover data-[state=active]:bg-white! data-[state=active]:text-night! data-[state=active]:shadow-none max-sm:px-[15px] max-sm:text-[15px]"
        >{{ label(name) }}</TabsTrigger>
      </TabsList>
      <TabsContent v-for="name in screens" :key="name" :value="name" force-mount class="data-[state=inactive]:hidden">
        <p class="mx-auto mt-5 min-h-[3em] max-w-[33em] text-[clamp(18px,1.7vw,21px)] text-night-dim max-sm:min-h-[6em]">{{ t(`screens.tabs.${name}.text`) }}</p>
        <div class="relative mx-auto mt-7 max-w-[1120px] overflow-hidden rounded-t-2xl bg-white before:absolute before:top-6 before:left-[18px] before:size-3 before:rounded-full before:bg-mac-red before:shadow-[20px_0_var(--color-mac-yellow),40px_0_var(--color-mac-green)] max-sm:before:top-2.5 max-sm:before:left-2 max-sm:before:size-[5px] max-sm:before:shadow-[9px_0_var(--color-mac-yellow),18px_0_var(--color-mac-green)] max-sm:mr-[calc(var(--gutter)*-1)] max-sm:rounded-tl-xl max-sm:rounded-tr-none">
          <img :src="images[name]" width="2240" height="1400" loading="lazy" :alt="t('screens.tabAlt', { tab: label(name) })" class="max-sm:w-[140%] max-sm:max-w-none">
        </div>
      </TabsContent>
    </Tabs>
  </section>
</template>
