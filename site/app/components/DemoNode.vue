<script setup lang="ts">
// One row of the hero demo: a task, a cache or an app that can be ticked.
defineProps<{
  label: string
  note: string
  tone: 'green' | 'blue' | 'violet' | 'amber'
  icon: 'branch' | 'folder' | 'trash'
  checked?: boolean
  locked?: boolean
  trash?: boolean
  dimmed?: boolean
  disabled?: boolean
}>()
defineEmits<{ toggle: [] }>()
</script>

<template>
  <button
    v-if="!locked"
    type="button"
    class="node"
    :class="[tone, { gone: dimmed }]"
    :aria-pressed="checked === true"
    :data-trash="trash ? '' : undefined"
    :disabled="disabled === true"
    @click="$emit('toggle')"
  >
    <i><AppIcon :name="icon" /></i>
    <span><b>{{ label }}</b><small>{{ note }}</small></span>
    <span class="box"><AppIcon name="check" /></span>
  </button>
  <div v-else class="node" :class="tone">
    <i><AppIcon :name="icon" /></i>
    <span><b>{{ label }}</b><small>{{ note }}</small></span>
    <AppIcon name="lockNode" />
  </div>
</template>
