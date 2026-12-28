<script setup lang="ts">
// Snowy hills with Prune's twigs on them, behind the demo.
</script>

<template>
  <div class="pointer-events-none absolute inset-x-0 -top-[70px] bottom-0" aria-hidden="true">
    <svg class="absolute inset-0 h-full w-full" viewBox="0 0 1440 600" preserveAspectRatio="none">
      <!-- The snow thins out into the page below. -->
      <defs>
        <linearGradient id="season-far" x1="0" y1="0" x2="0" y2="1"><stop offset=".6" stop-color="#dfeaf0" /><stop offset=".9" stop-color="#dfeaf0" stop-opacity="0" /></linearGradient>
        <linearGradient id="season-near" x1="0" y1="0" x2="0" y2="1"><stop offset=".6" stop-color="#fff" /><stop offset="1" stop-color="#fafaf8" /></linearGradient>
      </defs>
      <path d="M0 40C240 -30 480 50 760 22S1240 -34 1440 26V600H0Z" fill="url(#season-far)" />
      <path d="M0 96C300 42 520 112 820 82S1260 48 1440 100V600H0Z" fill="url(#season-near)" />
    </svg>
    <div class="absolute inset-x-0 top-0 mx-auto max-w-[1440px] max-xl:hidden">
      <SeasonTwig class="absolute -top-[92px] left-[54px] w-[134px] [--at:-0.4s]" tip="var(--color-bud)" />
      <SeasonTwig class="absolute -top-[36px] left-[214px] w-[78px] [--at:-1.5s]" tip="#e0a02c" />
      <SeasonTwig class="absolute top-[22px] left-[352px] w-[50px] [--at:-2.9s]" tip="var(--color-sky)" />
      <SeasonTwig class="absolute -top-[104px] right-[42px] w-[146px] [--at:-2.1s]" tip="var(--color-violet)" />
      <SeasonTwig class="absolute -top-[42px] right-[206px] w-[86px] [--at:-3.4s]" tip="var(--color-bud)" />
      <SeasonTwig class="absolute top-[14px] right-[344px] w-[54px] [--at:-0.9s]" tip="var(--color-sky)" />
    </div>
  </div>
</template>
