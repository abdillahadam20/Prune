<script setup lang="ts">
import { Folder } from 'lucide-vue-next'
import { computed } from 'vue'
import { gitRepos } from '../../git'
import { counted, tr } from '../../language'
import { state } from '../../state'
import { folderName } from '../../wording'
import HomeCard from './HomeCard.vue'
import StatBox from './StatBox.vue'

/** Changed files per project, its tasks included. */
const changes = computed(() => {
  const found = new Map<string, number>()
  for (const { repo, uncommittedFiles } of state.work?.items ?? []) if (uncommittedFiles) found.set(repo, (found.get(repo) ?? 0) + uncommittedFiles)
  return found
})
/** Newest first, and those with changes before the others. */
const shown = computed(() => [...gitRepos.value.filter((repo) => changes.value.has(repo)), ...gitRepos.value.filter((repo) => !changes.value.has(repo))].slice(0, 4))
</script>

<template>
  <HomeCard section="git" icon-class="text-red" class="bg-red/12">
    <span class="mt-1 truncate text-[13px] text-dim">{{ counted(gitRepos.length, 'project', 'proyek') }}</span>
    <span class="mt-3 flex items-start gap-[18px]">
      <span class="flex w-[130px] shrink-0"><StatBox :count="changes.size" :label="tr('with changes', 'ada perubahan')" tint="text-red" /></span>
      <span class="block min-w-0 flex-1 space-y-1">
        <span v-for="repo in shown" :key="repo" class="flex h-[26px] items-center gap-2.5 text-[13.5px]"><Folder :size="15" fill="currentColor" class="shrink-0 text-red" :class="{ 'opacity-35': !changes.has(repo) }" /><span class="min-w-0 flex-1 truncate font-medium">{{ folderName(repo) }}</span><span class="text-[13px] text-dim">{{ changes.has(repo) ? counted(changes.get(repo)!, 'file', 'file') : tr('no changes', 'tidak berubah') }}</span></span>
      </span>
    </span>
  </HomeCard>
</template>
