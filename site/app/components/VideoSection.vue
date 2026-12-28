<script setup lang="ts">
// A short film of the app with made-up data. It starts by itself once, when it comes into view.
const { t, locale } = useI18n()

const film = useAsset(`/video/prune-${locale.value}.mp4`)
const poster = useAsset(`/video/prune-${locale.value}.webp`)
const player = ref<HTMLVideoElement | null>(null)

onMounted(() => {
  const video = player.value
  if (!video || matchMedia('(prefers-reduced-motion: reduce)').matches) return
  const watcher = new IntersectionObserver(([entry]) => {
    if (!entry?.isIntersecting) return
    watcher.disconnect()
    video.play().catch(() => { /* The browser wants a click first; the controls are there. */ })
  }, { threshold: 0.6 })
  watcher.observe(video)
  onBeforeUnmount(() => watcher.disconnect())
})
</script>

<template>
  <section id="video" class="wrap py-[84px] text-center max-sm:py-[60px]">
    <h2 class="text-[clamp(36px,5vw,64px)]">{{ t('video.title') }}</h2>
    <p class="mx-auto mt-4 max-w-[33em] text-[clamp(18px,1.7vw,21px)] text-muted-foreground">{{ t('video.sub') }}</p>
    <!-- No sound in it, so there is nothing to caption. -->
    <video
      ref="player"
      class="mx-auto mt-9 block aspect-video w-full max-w-[1120px] rounded-[28px] bg-accent max-sm:rounded-2xl"
      :src="film"
      :poster="poster"
      width="1920"
      height="1080"
      preload="none"
      controls
      muted
      playsinline
      :aria-label="t('video.label')"
    />
  </section>
</template>
