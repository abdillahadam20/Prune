<script setup lang="ts">
import { tr } from '../../language'
import { isPlanned, state, toggle, type PlanItem } from '../../state'

/** The plan at the bottom removes what is ticked, after asking. */
defineProps<{ item: PlanItem | null; name: string; /** Why it cannot be picked now. */ blocker?: string | null }>()
</script>

<template>
  <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="!item || state.isRunningPlan" :title="blocker ?? undefined"
    :aria-label="tr(`Delete ${name}`, `Hapus ${name}`)" :checked="!!item && isPlanned(item)" @change="item && toggle(item)" />
</template>
