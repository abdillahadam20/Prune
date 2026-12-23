<script setup lang="ts">
// The Homebrew block with its copy button.
const { t } = useI18n()

const commands = 'brew tap abdillahadam20/prune https://github.com/abdillahadam20/Prune\nbrew install --cask abdillahadam20/prune/prune'
const code = ref<HTMLElement | null>(null)
const message = ref<'copied' | 'blocked' | ''>('')
let timer: ReturnType<typeof setTimeout> | undefined

async function copy() {
  const text = code.value?.textContent ?? ''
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
</script>

<template>
  <div class="relative rounded-[14px] bg-night text-white">
    <pre class="m-0 bg-none py-5 pr-24 pl-5 font-mono text-[14px] leading-[1.7] whitespace-pre-wrap break-words text-inherit"><code ref="code" class="bg-none p-0 font-[inherit] text-inherit">{{ commands }}</code></pre>
    <button
      type="button"
      class="absolute top-3 right-3 min-h-[34px] rounded-[9px] border-0 bg-code-button px-3 text-[13.5px] font-semibold text-white hover:bg-code-button-hover"
      @click="copy"
    >
      {{ message === 'copied' ? t('install.brew.copied') : message === 'blocked' ? t('install.brew.copyBlocked') : t('install.brew.copy') }}
    </button>
  </div>
</template>
