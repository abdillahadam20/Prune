<script setup lang="ts">
import { Cloud, GitBranch, Tag } from 'lucide-vue-next'
import { computed } from 'vue'
import type { GitRef, RefKind } from '../../api'
import { color, type Tint } from '../../colors'
import { git } from '../../git'
import { tr } from '../../language'

/** Branch and tag names on a commit. The first is shown, the rest become a number. */
const props = defineProps<{ refs: GitRef[]; /** The colour of the branch line they sit on. */ tint: Tint }>()

const icons: Record<RefKind, typeof Tag> = { tag: Tag, remote: Cloud, branch: GitBranch }
const isHere = (ref: GitRef) => ref.kind === 'branch' && ref.name === git.copy?.branch
const rank = (ref: GitRef) => ref.kind === 'branch' ? (isHere(ref) ? 0 : 1) : ref.kind === 'tag' ? 2 : 3
const sorted = computed(() => [...props.refs].sort((a, b) => rank(a) - rank(b)))
const first = computed(() => sorted.value[0])
const rest = computed(() => sorted.value.slice(1))
const look = (ref: GitRef) => {
  const own = ref.kind === 'tag' ? 'amber' : ref.kind === 'remote' ? 'dim' : props.tint
  return isHere(ref) ? { color: 'var(--color-surface)', background: color(own) } : { color: color(own), background: color(own, 0.12) }
}
/** Both ends of a long name. */
const shortened = (name: string) => (name.length > 22 ? name.slice(0, 10) + '…' + name.slice(-11) : name)
</script>

<template>
  <span v-if="first" :title="first.name" class="flex h-5 shrink-0 items-center gap-1 rounded-[5px] px-[7px] text-[11.5px] font-semibold" :style="look(first)">
    <component :is="icons[first.kind]" :size="10" :stroke-width="2.5" /><span class="max-w-[92px] truncate wide:max-w-none">{{ shortened(first.name) }}</span><span v-if="isHere(first)" class="-ml-1 hidden wide:inline">{{ tr(', you are here', ', kamu di sini') }}</span>
  </span>
  <span v-if="rest.length" :title="rest.map((ref) => ref.name).join(', ')" class="shrink-0 text-[11.5px] font-medium text-dim">+{{ rest.length }}</span>
</template>
