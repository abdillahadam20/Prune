<script setup lang="ts">
import { ChevronRight, Eye, FileSearch, FolderPlus, Lock, Search } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import LanguageSwitch from '../components/LanguageSwitch.vue'
import PruneMark from '../components/PruneMark.vue'
import { tr } from '../language'
import { start, startWithFolders } from '../state'

const failed = ref(false)
const choose = () => startWithFolders().then(() => { failed.value = false }, () => { failed.value = true })

const points = computed(() => [
  { icon: Eye, title: tr('Looks first', 'Melihat dulu'), text: tr('Nothing is deleted until you confirm it.', 'Tidak ada yang dihapus sebelum kamu konfirmasi.') },
  { icon: Lock, title: tr('Stays on this PC', 'Tetap di PC ini'), text: tr('No account, no server and no tracking.', 'Tanpa akun, server, atau pelacakan.') },
  { icon: FileSearch, title: tr('Reads names, sizes and dates', 'Membaca nama, ukuran, dan tanggal'), text: tr('In git projects, git also checks which files changed.', 'Di proyek git, git juga memeriksa file mana yang berubah.') },
])
</script>

<template>
  <div class="flex h-full">
    <section class="flex w-[480px] shrink-0 flex-col justify-center border-r border-line bg-rail pr-10 pl-14 wide:w-[620px] wide:pl-24">
      <PruneMark class="h-[70px] self-start" />
      <h1 class="mt-8 text-[32px] leading-tight font-bold tracking-tight wide:text-[40px]">{{ tr('See what fills your PC, then clean it up', 'Lihat apa yang memenuhi PC kamu, lalu rapikan') }}</h1>
      <ul class="mt-10 space-y-6">
        <li v-for="point in points" :key="point.title" class="flex gap-3.5">
          <span class="grid size-9 shrink-0 place-items-center rounded-[10px] bg-green/12 text-green"><component :is="point.icon" :size="17" /></span>
          <div><p class="text-[15px] font-semibold">{{ point.title }}</p><p class="mt-0.5 text-[13.5px] text-dim">{{ point.text }}</p></div>
        </li>
      </ul>
      <LanguageSwitch class="mt-12 w-52" />
    </section>
    <section class="flex flex-1 flex-col justify-center px-12 wide:px-20">
      <div class="max-w-[520px]">
        <h2 class="mb-5 text-xl font-bold">{{ tr('Where should Prune look for your work?', 'Di mana Prune boleh mencari pekerjaanmu?') }}</h2>
        <button class="flex w-full gap-4 rounded-xl bg-brand p-5 text-left text-white" @click="start">
          <Search :size="22" class="mt-0.5 shrink-0" />
          <span class="flex-1"><span class="block text-base font-semibold">{{ tr('Find it for me', 'Carikan otomatis') }}</span>
            <span class="mt-1 block text-[13.5px] leading-relaxed text-white/90">{{ tr('Looks for projects in your user folder, and for recent work in Desktop, Documents and Downloads.', 'Mencari proyek di folder pengguna kamu, dan pekerjaan terbaru di Desktop, Documents, dan Downloads.') }}</span></span>
          <ChevronRight :size="16" class="mt-1 shrink-0" />
        </button>
        <button class="mt-3.5 flex w-full gap-4 rounded-xl border border-line bg-surface p-5 text-left hover:bg-rail" @click="choose">
          <FolderPlus :size="22" class="mt-0.5 shrink-0" />
          <span class="flex-1"><span class="block text-base font-semibold">{{ tr('I choose the folders', 'Saya pilih foldernya') }}</span>
            <span class="mt-1 block text-[13.5px] leading-relaxed text-dim">{{ tr('Looks for work only in the folders you pick, on an external disk too.', 'Hanya mencari pekerjaan di folder yang kamu pilih, termasuk di disk eksternal.') }}</span></span>
          <ChevronRight :size="16" class="mt-1 shrink-0" />
        </button>
        <p v-if="failed" role="alert" class="mt-3 text-[13px] text-amber">{{ tr('The window for choosing folders did not open. Try again.', 'Jendela untuk memilih folder tidak terbuka. Coba lagi.') }}</p>
        <p class="mt-5 text-[13px] leading-relaxed text-dim">{{ tr('Either way, Prune also measures caches, apps and big folders. You can change this later on the Work screen.', 'Apa pun pilihannya, Prune juga mengukur cache, app, dan folder besar. Pilihan ini bisa diganti nanti di layar Pekerjaan.') }}</p>
      </div>
    </section>
  </div>
</template>
