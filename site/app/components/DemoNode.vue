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

const tones = {
  green: 'bg-accent text-primary',
  blue: 'bg-sky-soft text-sky',
  violet: 'bg-violet-soft text-violet',
  amber: 'bg-amber-soft text-amber',
}
</script>

<template>
  <button
    v-if="!locked"
    type="button"
    class="group grid w-full grid-cols-[44px_1fr_22px] items-center gap-3 rounded-2xl border border-border bg-white py-[13px] pr-4 pl-[13px] text-left transition-[opacity,transform,border-color] duration-500 ease-[cubic-bezier(.5,0,.8,1)] hover:border-input disabled:pointer-events-none max-sm:grid-cols-[1fr_22px] max-sm:rounded-[13px] max-sm:p-3"
    :class="{ 'translate-y-3 opacity-35': dimmed }"
    :aria-pressed="checked === true"
    :disabled="disabled === true"
    @click="$emit('toggle')"
  >
    <i
      class="grid size-11 place-items-center rounded-[11px] [&_svg]:size-[21px] max-sm:hidden"
      :class="tones[tone]"
    ><AppIcon :name="icon" /></i>
    <span>
      <b class="block text-base leading-[1.3] font-semibold max-sm:text-[15px]">{{ label }}</b>
      <small class="block text-[13.5px] text-muted-foreground max-sm:text-[12.5px]">{{ note }}</small>
    </span>
    <span
      class="grid size-[21px] place-items-center rounded-[6px] border-2 border-input [&_svg]:size-[13px] [&_svg]:stroke-white [&_svg]:stroke-[3]"
      :class="checked ? 'border-primary bg-primary' : ''"
    >
      <AppIcon v-if="checked" name="check" />
    </span>
  </button>
  <div
    v-else
    class="grid w-full grid-cols-[44px_1fr_22px] items-center gap-3 rounded-2xl border border-border bg-white py-[13px] pr-4 pl-[13px] text-left max-sm:grid-cols-[1fr_22px] max-sm:rounded-[13px] max-sm:p-3"
  >
    <i class="grid size-11 place-items-center rounded-[11px] [&_svg]:size-[21px] max-sm:hidden" :class="tones[tone]"><AppIcon :name="icon" /></i>
    <span>
      <b class="block text-base leading-[1.3] font-semibold max-sm:text-[15px]">{{ label }}</b>
      <small class="block text-[13.5px] text-muted-foreground max-sm:text-[12.5px]">{{ note }}</small>
    </span>
    <AppIcon name="lockNode" />
  </div>
</template>
