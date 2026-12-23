<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { computed } from 'vue'
import { commitTicked, draft, git, openItem, ticked } from '../../git'
import { counted, tr } from '../../language'

/** Why a commit is not possible here, if so. */
const obstacle = computed(() => {
  if (git.copy?.isUnfinished) return tr('A merge or rebase is not finished. Finish it in your git app first.', 'Ada merge atau rebase yang belum selesai. Selesaikan dulu di aplikasi git kamu.')
  if (!git.copy?.branch) return tr('This folder is not on a branch, so a commit could get lost.', 'Folder ini tidak berada di branch mana pun, jadi commit-nya bisa hilang.')
  if (!git.copy.author) return tr('Git does not know your name yet. Set user.name and user.email first.', 'Git belum tahu namamu. Atur user.name dan user.email dulu.')
  return null
})
const program = computed(() => openItem.value?.runningProgram)
const isReady = computed(() => !git.running && ticked.value.length > 0 && draft.value.summary.trim() !== '')
const label = computed(() => {
  const files = counted(ticked.value.length, 'file', 'file')
  return tr(`Commit ${files} to ${git.copy?.branch}`, `Commit ${files} ke ${git.copy?.branch}`)
})
const field = 'w-full rounded-lg border border-line bg-white px-[11px] py-2 text-[13.5px] placeholder:font-normal placeholder:text-faint'
</script>

<template>
  <form class="shrink-0 space-y-2.5 border-t border-line px-8 py-4 min-[1320px]:px-14" @submit.prevent="isReady && commitTicked()" @keydown.ctrl.enter="isReady && commitTicked()">
    <p v-if="obstacle" class="text-[13px] text-amber">{{ obstacle }}</p>
    <template v-else>
      <p v-if="program" class="text-[12.5px] text-amber">{{ tr(`${program} is working in this folder, so files may still change.`, `${program} sedang bekerja di folder ini, jadi filenya mungkin masih berubah.`) }}</p>
      <input v-model="draft.summary" :disabled="git.running !== null" :aria-label="tr('What did you change?', 'Apa yang kamu ubah?')" :placeholder="tr('What did you change?', 'Apa yang kamu ubah?')" :class="field" class="font-medium" @keydown.enter.exact.prevent />
      <textarea v-model="draft.body" rows="2" :disabled="git.running !== null" :aria-label="tr('Why? (optional)', 'Kenapa? (boleh kosong)')" :placeholder="tr('Why? (optional)', 'Kenapa? (boleh kosong)')" :class="field" class="block resize-none" />
      <button :disabled="!isReady" class="flex h-10 w-full items-center justify-center gap-2 rounded-[9px] px-3 text-sm font-semibold" :class="isReady ? 'bg-brand text-white' : 'cursor-default bg-selected text-dim'">
        <LoaderCircle v-if="git.running === 'commit'" :size="15" class="animate-spin" /><span class="truncate">{{ label }}</span>
      </button>
      <p class="truncate text-xs text-dim">{{ tr('Signed as ', 'Atas nama ') + git.copy?.author }}</p>
    </template>
  </form>
</template>
