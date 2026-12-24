<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { computed, shallowRef, watch } from 'vue'
import { gitLines, type BranchLine } from '../../api'
import { git } from '../../git'
import { tr } from '../../language'
import BranchLines from './BranchLines.vue'
import CommitDetail from './CommitDetail.vue'
import CommitList from './CommitList.vue'

/** Branches at the left, the commits of the chosen one, and what the clicked commit changed. */
const read = shallowRef<{ repo: string; lines: BranchLine[] } | null>(null)
let asked = 0
watch([() => git.repo, () => git.changes, () => JSON.stringify(git.branches)], async () => {
  const repo = git.repo
  if (!repo) return
  const ask = ++asked
  const lines = await gitLines(repo).catch(() => [])
  if (ask === asked) read.value = { repo, lines }
}, { immediate: true })

const lines = computed(() => read.value && read.value.repo === git.repo && (git.copy || git.isUnreadable) ? read.value.lines : null)
const chosen = computed(() => {
  const { scope } = git
  if (scope === 'all') return null
  const name = scope === 'current' ? git.copy?.branch : scope.branch
  return lines.value?.find((line) => line.name === name) ?? null
})
</script>

<template>
  <div class="flex min-h-0 flex-1 gap-[18px] px-8 wide:gap-[26px] wide:px-12">
    <template v-if="lines">
      <BranchLines v-if="lines.length" :lines="lines" :chosen="chosen" class="w-[200px] shrink-0 wide:w-[268px]" />
      <CommitList :key="`${git.repo} ${chosen?.name ?? ''}`" :line="chosen" class="flex-1" />
    </template>
    <p v-else class="flex flex-1 items-start p-3 text-dim"><LoaderCircle v-if="git.repo" :size="16" class="animate-spin" /></p>
    <aside class="mb-6 w-[360px] shrink-0 overflow-y-auto rounded-2xl bg-paper p-6 wide:w-[490px]">
      <CommitDetail v-if="git.commit" :key="git.commit" :lines="lines ?? []" />
      <p v-else class="grid h-full place-items-center text-center text-[14px] text-dim">{{ tr('Click a commit to see what changed.', 'Klik satu commit untuk melihat apa yang berubah.') }}</p>
    </aside>
  </div>
</template>
