<script setup lang="ts">
import { Lock } from 'lucide-vue-next'
import type { FolderEntry } from '../../api'
import { isTicked, setTicked } from '../../browser'
import { whyNot } from '../../files'
import { tr } from '../../language'
import { state } from '../../state'
import { folderName } from '../../wording'

defineProps<{ entry: FolderEntry }>()
</script>

<template>
  <span v-if="entry.blocker" role="img" :title="whyNot(entry) ?? ''" :aria-label="whyNot(entry) ?? ''" class="grid size-[18px] shrink-0 place-items-center text-dim"><Lock :size="13" :stroke-width="2.5" /></span>
  <input v-else type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="state.isRunningPlan" :checked="isTicked(entry)" :title="isTicked(entry) ? tr('In the plan. Click to keep it.', 'Ada di rencana. Klik untuk menyimpannya.') : tr('Add to plan', 'Masukkan ke rencana')"
    :aria-label="tr(`Delete ${folderName(entry.path)}`, `Hapus ${folderName(entry.path)}`)" @change="setTicked([entry], !isTicked(entry))" />
</template>
