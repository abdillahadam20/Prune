<script setup lang="ts">
import { onMounted, useTemplateRef, type Component } from 'vue'
import { tr } from '../language'

/** Prune's own question before something happens. The window behind it waits. */
withDefaults(defineProps<{ icon: Component; title: string; action: string; cancel?: string; isDestructive?: boolean; isReady?: boolean; hasCancel?: boolean }>(), { isReady: true, hasCancel: true })
defineEmits<{ cancel: []; confirm: [] }>()

const dialog = useTemplateRef('dialog')
onMounted(() => dialog.value?.showModal())
</script>

<template>
  <dialog ref="dialog" aria-labelledby="question" class="m-auto w-[400px] rounded-2xl bg-solid p-[26px] text-[13.5px] text-dim shadow-2xl backdrop:bg-black/35" @cancel.prevent="$emit('cancel')">
    <span class="grid size-11 place-items-center rounded-xl" :class="isDestructive ? 'bg-red/11 text-red' : 'bg-accent/11 text-accent'"><component :is="icon" :size="20" class="max-h-[26px]" /></span>
    <h2 id="question" class="mt-4 text-[21px] leading-snug font-bold break-words text-ink">{{ title }}</h2>
    <form @submit.prevent="isReady && $emit('confirm')">
      <div class="mt-2"><slot /></div>
      <!-- Cancel comes first, so it has the focus and Return does not go ahead by itself. -->
      <div class="mt-6 flex gap-2.5 text-sm font-semibold">
        <button v-if="hasCancel" type="button" class="h-[42px] flex-1 rounded-[10px] bg-selected text-ink" @click="$emit('cancel')">{{ cancel ?? tr('Cancel', 'Batal') }}</button>
        <button :disabled="!isReady" class="h-[42px] flex-1 rounded-[10px] text-white disabled:opacity-45" :class="isDestructive ? 'bg-danger' : 'bg-brand'">{{ action }}</button>
      </div>
    </form>
  </dialog>
</template>
