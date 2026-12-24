<script setup lang="ts">
import { ChevronDown, SquareArrowOutUpRight } from 'lucide-vue-next'
import { onMounted, ref, useTemplateRef } from 'vue'
import { tools, type Tool } from '../../api'
import { tr } from '../../language'

/** Hidden when no known git app or editor is installed. */
const emit = defineEmits<{ open: [tool: string] }>()
const found = ref<Tool[]>([])
const isOpen = ref(false)
const button = useTemplateRef('button')
onMounted(async () => { found.value = await tools().catch(() => []) })

function close() {
  isOpen.value = false
  button.value?.focus()
}
function pick(tool: Tool) {
  close()
  emit('open', tool.id)
}
</script>

<template>
  <div v-if="found.length" class="relative" @keydown.escape="close">
    <button ref="button" type="button" :aria-expanded="isOpen" class="flex h-[38px] items-center gap-2 rounded-[9px] border border-line bg-surface px-3.5 text-[13.5px] font-medium hover:bg-rail" @click="isOpen = !isOpen">
      <SquareArrowOutUpRight :size="15" />{{ tr('Open in', 'Buka di') }}<ChevronDown :size="12" :stroke-width="3" class="text-dim" />
    </button>
    <template v-if="isOpen">
      <div class="fixed inset-0 z-10" @click="close" />
      <div class="absolute top-full left-0 z-20 mt-1.5 min-w-[190px] rounded-xl border border-line bg-surface p-1.5 text-[13.5px] shadow-xl">
        <button v-for="tool in found" :key="tool.id" type="button" class="block w-full rounded-lg px-2.5 py-1.5 text-left hover:bg-rail" @click="pick(tool)">{{ tool.name }}</button>
      </div>
    </template>
  </div>
</template>
