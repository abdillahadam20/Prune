<script setup lang="ts">
// The screens tab strip: one picture and one line of text per screen.
const { t } = useI18n()

const screens = ['overview', 'work', 'clean', 'optimize', 'uninstall'] as const
type Screen = (typeof screens)[number]

const active = ref<Screen>('overview')
const buttons = ref<Array<HTMLButtonElement | null>>([])
const images = Object.fromEntries(screens.map(name => [name, useAsset(`/img/screen-${name}.webp`)])) as Record<Screen, string>

const label = (name: Screen) => t(`screens.tabs.${name}.label`)

function move(event: KeyboardEvent, i: number) {
  const step = event.key === 'ArrowRight' ? 1 : event.key === 'ArrowLeft' ? -1 : 0
  if (!step) return
  const next = (i + step + screens.length) % screens.length
  buttons.value[next]?.focus()
  active.value = screens[next] as Screen
}

onMounted(() => {
  screens.forEach(name => { new Image().src = images[name] })
})
</script>

<template>
  <section class="stage center">
    <h2 class="big">{{ t('screens.title') }}</h2>
    <div class="tabs" role="tablist" :aria-label="t('screens.tablist')">
      <button
        v-for="(name, i) in screens"
        :key="name"
        :ref="el => { buttons[i] = el as HTMLButtonElement | null }"
        type="button"
        role="tab"
        aria-controls="screen"
        :aria-selected="active === name"
        :tabindex="active === name ? 0 : -1"
        @click="active = name"
        @keydown="move($event, i)"
      >{{ label(name) }}</button>
    </div>
    <div id="screen" role="tabpanel">
      <p id="screentext" class="sub">{{ t(`screens.tabs.${active}.text`) }}</p>
      <div class="window">
        <img id="shot" :src="images[active]" width="2240" height="863" :alt="t('screens.tabAlt', { tab: label(active) })">
      </div>
    </div>
  </section>
</template>
