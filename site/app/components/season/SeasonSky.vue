<script setup lang="ts">
// Falling snow and fireworks beside the headline. Decoration only, never in the way of a click.
const flakes = Array.from({ length: 44 }, (_, i) => {
  const random = (salt: number) => { const x = Math.sin(i * 12.9898 + salt * 78.233) * 43758.5453; return x - Math.floor(x) }
  const seconds = 14 + random(3) * 14
  return { left: `${(random(1) * 100).toFixed(2)}%`, width: `${4 + Math.round(random(2) * 4)}px`, animationDuration: `${seconds.toFixed(1)}s`, animationDelay: `${(-random(4) * seconds).toFixed(1)}s` }
})
</script>

<template>
  <div class="pointer-events-none absolute inset-0 overflow-hidden" aria-hidden="true">
    <div v-for="(flake, i) in flakes" :key="i" class="flake" :style="flake" />
    <div class="absolute inset-x-0 top-0 mx-auto max-w-[1440px] max-xl:hidden">
      <SeasonFirework class="burst absolute top-[132px] left-[18px] w-[208px]" color="var(--primary)" tip="#e0a02c" />
      <SeasonFirework class="burst absolute top-[134px] right-[22px] w-[186px] [animation-delay:.25s]" color="var(--color-violet)" tip="var(--color-sky)" />
      <SeasonFirework class="burst absolute top-[488px] left-[184px] w-[104px] [animation-delay:.5s]" color="var(--color-sky)" tip="var(--color-violet)" :rays="10" />
      <SeasonFirework class="burst absolute top-[462px] right-[170px] w-[116px] [animation-delay:.7s]" color="#e0a02c" tip="var(--primary)" :rays="10" />
    </div>
  </div>
</template>

<style scoped>
.flake {
  position: absolute;
  top: 0;
  aspect-ratio: 1;
  border-radius: 50%;
  background: #c9dbe6;
  animation: fall linear infinite;
}
.burst { animation: burst .9s cubic-bezier(.2, .8, .3, 1) backwards; }
@keyframes fall {
  from { transform: translate(0, 60px); }
  50% { transform: translate(18px, 560px); }
  to { transform: translate(-6px, 1060px); }
}
@keyframes burst {
  from { transform: scale(.2); opacity: 0; }
}
@media (prefers-reduced-motion: reduce) {
  .flake { animation-play-state: paused; }
  .burst { animation: none; }
}
</style>
