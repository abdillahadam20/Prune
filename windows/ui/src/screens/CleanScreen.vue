<script setup lang="ts">
import { Check, Folder, LoaderCircle, Lock } from 'lucide-vue-next'
import { computed } from 'vue'
import { counted, gigabytes, tr } from '../language'
import { cleanItems, isPlanned, state, toggle, total } from '../state'
import { subtitle } from '../wording'

const title = computed(() => {
  if (!state.cleanable) return tr('Clean', 'Bersihkan')
  const size = gigabytes(total(cleanItems.value))
  return cleanItems.value.length ? tr(`${size} can be freed`, `${size} bisa dibebaskan`) : tr('All clean', 'Sudah bersih')
})
const lists = computed(() => [
  {
    title: tr('Finished tasks', 'Pekerjaan yang sudah selesai'), unit: ['task', 'pekerjaan'] as const, items: cleanItems.value.filter((item) => item.work),
    empty: tr('No task is safe to delete yet.', 'Belum ada pekerjaan yang aman dihapus.'), effect: tr('Deletes the copy and its branch', 'Salinan dan branch-nya dihapus'),
  },
  {
    title: tr('Temporary files', 'File sementara'), unit: ['kind', 'jenis'] as const, items: cleanItems.value.filter((item) => !item.work),
    empty: tr('No temporary files can be deleted right now.', 'Tidak ada file sementara yang bisa dihapus sekarang.'), effect: tr('Rebuilt automatically', 'Dibuat ulang otomatis'),
  },
])
</script>

<template>
  <header class="mb-8">
    <h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ title }}</h1>
    <p class="mt-1.5 text-[15px] text-dim">{{ tr('Only things that are safe to delete show up here. Untick anything you want to keep.', 'Hanya yang aman dihapus yang muncul di sini. Hapus centang kalau ada yang masih mau kamu simpan.') }}</p>
  </header>
  <p v-if="state.scanFailed" class="text-amber">{{ tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') }}</p>
  <p v-else-if="!state.cleanable" class="flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring sizes…', 'Menghitung ukuran…') }}</p>
  <fieldset v-else :disabled="state.isRunningPlan">
    <section v-for="list in lists" :key="list.title" class="mb-8">
      <h2 class="flex justify-between border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">{{ list.title }}
        <span v-if="list.items.length" class="text-[13px] font-normal text-dim">{{ counted(list.items.length, list.unit[0], list.unit[1]) }}, {{ gigabytes(total(list.items)) }}</span></h2>
      <p v-if="!list.items.length" class="border-b border-line py-4 text-sm text-dim">{{ list.empty }}</p>
      <label v-for="item in list.items" :key="item.id" :title="item.path" class="flex cursor-pointer items-center gap-3.5 border-b border-line py-2.5">
        <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :checked="isPlanned(item)" @change="toggle(item)" />
        <span class="grid size-8 shrink-0 place-items-center rounded-lg bg-green/12 text-green"><component :is="item.work ? Check : Folder" :size="15" :stroke-width="2.25" /></span>
        <span class="min-w-0 flex-1"><span class="block truncate text-[15px] font-medium">{{ item.name }}</span>
          <span class="block truncate text-[12.5px] text-dim">{{ item.work ? subtitle(item.work) : item.path }}</span></span>
        <span class="hidden w-[210px] shrink-0 text-[13px] text-dim min-[1320px]:block">{{ list.effect }}</span>
        <span class="w-[72px] shrink-0 text-right text-[15px] font-medium tabular-nums">{{ gigabytes(item.bytes) }}</span>
      </label>
    </section>
    <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
      <Lock :size="14" class="mt-0.5 shrink-0" />
      <div class="space-y-1.5">
        <p>{{ tr('Tasks that are in use, have uncommitted files, or hold local files such as .env never show up here.', 'Pekerjaan yang sedang dipakai, punya file belum disimpan, atau punya file lokal seperti .env tidak pernah muncul di sini.') }}</p>
        <p>{{ tr('Temporary files of open apps are skipped. Quit an app to include its files.', 'File sementara milik app yang sedang terbuka dilewati. Tutup app-nya kalau mau ikut dibersihkan.') }}</p>
      </div>
    </div>
  </fieldset>
</template>
