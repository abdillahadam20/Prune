<script setup lang="ts">
// The Homebrew command with its copy button.
import { Check, Copy } from '@lucide/vue'

const { t } = useI18n()

const command = 'brew install --cask abdillahadam20/tap/prune'
const code = ref<HTMLElement | null>(null)
const message = ref<'copied' | 'blocked' | ''>('')
let timer: ReturnType<typeof setTimeout> | undefined

async function copy() {
  try {
    await navigator.clipboard.writeText(command)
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
  <div class="flex overflow-hidden rounded-2xl bg-night text-left text-white">
    <pre class="m-0 min-w-0 flex-1 overflow-x-auto py-4 pl-5 font-mono text-[14px] leading-[1.75]" tabindex="0"><code ref="code" class="block w-max bg-none p-0 pr-5 font-[inherit] text-inherit"><span class="block before:mr-3 before:text-command before:select-none before:content-['$']">{{ command }}</span></code></pre>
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
</template>
