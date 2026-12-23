<script setup lang="ts">
import { CircleCheck, TriangleAlert, X } from 'lucide-vue-next'
import { git } from '../../git'
import { tr } from '../../language'
import SignInGuide from './SignInGuide.vue'
</script>

<template>
  <div v-if="git.notice" class="relative mt-3 flex max-h-[45vh] gap-3 overflow-y-auto rounded-[10px] bg-rail p-3.5 pr-10 text-[13px]" role="status">
    <CircleCheck v-if="git.notice.kind === 'done'" :size="16" class="mt-0.5 shrink-0 text-green" />
    <TriangleAlert v-else :size="16" class="mt-0.5 shrink-0 text-amber" />
    <SignInGuide v-if="git.notice.kind === 'signIn'" :sign-in="git.notice.signIn" />
    <div v-else class="min-w-0 flex-1">
      <p>{{ git.notice.text }}</p>
      <pre v-if="git.notice.kind === 'problem' && git.notice.details" class="mt-2 font-mono text-[11.5px] break-words whitespace-pre-wrap text-dim select-text">{{ git.notice.details }}</pre>
    </div>
    <button type="button" class="absolute top-2.5 right-2.5 grid size-6 place-items-center text-dim" :aria-label="tr('Close', 'Tutup')" @click="git.notice = null"><X :size="14" /></button>
  </div>
</template>
