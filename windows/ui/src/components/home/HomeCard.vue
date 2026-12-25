<script setup lang="ts">
import { go, type Section } from '../../state'
import { sections } from '../../wording'

/** Shared frame and header of the cards on Home. The whole card opens its screen. */
defineProps<{ section: Section; title?: string; iconClass: string }>()
</script>

<template>
  <button type="button" class="pane relative flex min-w-0 flex-col items-stretch rounded-2xl p-[22px] text-left" @click="go(section)">
    <span class="flex items-center gap-2 text-[19px] leading-6 font-bold"><component :is="sections[section].icon" :size="21" :class="iconClass" />{{ title ?? sections[section].title() }}</span>
    <slot />
  </button>
</template>
