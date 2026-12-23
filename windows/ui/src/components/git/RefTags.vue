<script setup lang="ts">
import { Cloud, GitBranch, Tag } from 'lucide-vue-next'
import { computed } from 'vue'
import type { GitRef, RefKind } from '../../api'

/** Branch and tag names on a commit. The rest become a number. */
const props = withDefaults(defineProps<{ refs: GitRef[]; shown?: number }>(), { shown: 1 })

const icons: Record<RefKind, typeof Tag> = { tag: Tag, remote: Cloud, branch: GitBranch }
const tints: Record<RefKind, string> = { tag: 'text-amber bg-amber/12', remote: 'text-dim bg-dim/12', branch: 'text-brand bg-brand/12' }

const tags = computed(() => props.refs.slice(0, props.shown))
const rest = computed(() => props.refs.slice(props.shown))

/** Both ends of a long name, shortened here because a fixed frame leaves a gap behind the tag. */
const shortened = (name: string) => (name.length > 26 ? name.slice(0, 12) + '…' + name.slice(-13) : name)
</script>

<template>
  <span v-for="ref in tags" :key="ref.name" :title="ref.name" class="flex h-5 shrink-0 items-center gap-1 rounded-[5px] px-[7px] text-[11.5px] font-medium" :class="tints[ref.kind]">
    <component :is="icons[ref.kind]" :size="9" :stroke-width="2.5" />{{ shortened(ref.name) }}
  </span>
  <span v-if="rest.length" :title="rest.map((ref) => ref.name).join(', ')" class="text-[11.5px] font-medium text-dim">+{{ rest.length }}</span>
</template>
