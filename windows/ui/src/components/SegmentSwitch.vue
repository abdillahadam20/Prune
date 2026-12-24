<script setup lang="ts" generic="Value extends string">
/** The parts of one control, so it is clear that one of them is always on. */
defineProps<{ label: string; options: [Value, string][] }>()
const chosen = defineModel<Value>({ required: true })
</script>

<template>
  <div role="group" :aria-label="label" class="flex gap-0.5 rounded-[9px] bg-selected p-[3px] text-[12.5px]">
    <button v-for="[value, name] in options" :key="value" type="button" :aria-pressed="chosen === value" class="h-[26px] flex-1 rounded-[6.5px] px-2.5 whitespace-nowrap"
      :class="chosen === value ? 'bg-raised font-semibold shadow-sm' : 'text-dim'" @click="chosen = value">{{ name }}</button>
  </div>
</template>
