<script setup lang="ts">
import { Check, Plus } from 'lucide-vue-next'
import { computed } from 'vue'
import { tr } from '../../language'
import { isPlanned, state, toggle, type PlanItem } from '../../state'
import ActionButton from './ActionButton.vue'

const props = defineProps<{ item: PlanItem }>()
const planned = computed(() => isPlanned(props.item))
</script>

<template>
  <!-- Green only for what is safe to delete. -->
  <ActionButton :icon="planned ? Check : Plus" :is-main="!planned && !item.isOpenTask" :disabled="state.isRunningPlan" :title="planned ? tr('Click to take it out of the plan', 'Klik untuk mengeluarkannya dari rencana') : undefined" @click="toggle(item)">
    {{ planned ? tr('In the plan', 'Ada di rencana') : tr('Add to plan', 'Masukkan ke rencana') }}
  </ActionButton>
</template>
