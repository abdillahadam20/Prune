<script setup lang="ts">
// The Homebrew commands with their copy button. `strip` is the slim one under the headline.
import { Check, Copy } from '@lucide/vue'

defineProps<{ strip?: boolean }>()
const { t } = useI18n()

const commands = 'brew tap abdillahadam20/prune https://github.com/abdillahadam20/Prune\nbrew install --cask abdillahadam20/prune/prune'
const lines = commands.split('\n')
const code = ref<HTMLElement | null>(null)
const message = ref<'copied' | 'blocked' | ''>('')
let timer: ReturnType<typeof setTimeout> | undefined

async function copy() {
  const text = commands
  try {
    await navigator.clipboard.writeText(text)
    message.value = 'copied'
  } catch {
    // Copying is blocked here, so leave the text selected for the keyboard shortcut.
    const range = document.createRange()
    if (code.value) {
      range.selectNodeContents(code.value)
      const selection = getSelection()
      selection?.removeAllRanges()
      selection?.addRange(range)
    }
    message.value = 'blocked'
  }
  clearTimeout(timer)
  timer = setTimeout(() => { message.value = '' }, 2000)
}

onBeforeUnmount(() => clearTimeout(timer))

const label = computed(() => t(message.value === 'copied' ? 'install.brew.copied' : message.value === 'blocked' ? 'install.brew.copyBlocked' : 'install.brew.copy'))
</script>

<template>
  <div v-if="strip" class="flex overflow-hidden rounded-2xl bg-night text-left text-white">
    <pre class="m-0 min-w-0 flex-1 overflow-x-auto py-4 pl-5 font-mono text-[14px] leading-[1.75]" tabindex="0"><code ref="code" class="block w-max bg-none p-0 pr-5 font-[inherit] text-inherit"><span v-for="line in lines" :key="line" class="block before:mr-3 before:text-command before:select-none before:content-['$']">{{ line }}</span></code></pre>
    <button
      type="button"
      class="grid w-[60px] shrink-0 place-items-center border-l border-white/15 hover:bg-code-button focus-visible:-outline-offset-3"
      :aria-label="label"
      :title="label"
      @click="copy"
    >
      <Check v-if="message === 'copied'" class="size-5 text-command" aria-hidden="true" />
      <Copy v-else class="size-5" aria-hidden="true" />
    </button>
    <span class="sr-only" role="status">{{ message ? label : '' }}</span>
  </div>
  <div v-else class="relative rounded-[14px] bg-night text-white">
    <pre class="m-0 bg-none py-5 pr-24 pl-5 font-mono text-[14px] leading-[1.7] whitespace-pre-wrap break-words text-inherit"><code ref="code" class="bg-none p-0 font-[inherit] text-inherit">{{ commands }}</code></pre>
    <button
      type="button"
      class="absolute top-3 right-3 min-h-[34px] rounded-[9px] border-0 bg-code-button px-3 text-[13.5px] font-semibold text-white hover:bg-code-button-hover"
      @click="copy"
    >
      {{ label }}
    </button>
  </div>
</template>
