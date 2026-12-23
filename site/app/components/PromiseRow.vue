<script setup lang="ts">
// A static row in a promise picture: a task or cache that Prune leaves alone.
defineProps<{
  label: string
  note: string
  tone: 'green' | 'blue' | 'violet' | 'amber'
  icon: 'branch' | 'folder' | 'trash' | 'lock'
}>()

const tones = {
  green: 'bg-accent text-primary',
  blue: 'bg-sky-soft text-sky',
  violet: 'bg-violet-soft text-violet',
  amber: 'bg-amber-soft text-amber',
}
</script>

<template>
  <div class="grid w-full grid-cols-[44px_1fr_22px] items-center gap-3 rounded-2xl border border-border bg-white py-[13px] pr-4 pl-[13px] text-left max-sm:grid-cols-[1fr_22px] max-sm:rounded-[13px] max-sm:p-3">
    <i class="grid size-11 place-items-center rounded-[11px] [&_svg]:size-[21px] max-sm:hidden" :class="tones[tone]"><AppIcon :name="icon" /></i>
    <span>
      <b class="block text-base leading-[1.3] font-semibold max-sm:text-[15px]">{{ label }}</b>
      <small class="block text-[13.5px] text-muted-foreground max-sm:text-[12.5px]">{{ note }}</small>
    </span>
  </div>
</template>
