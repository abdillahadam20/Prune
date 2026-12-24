import { isTauri } from '@tauri-apps/api/core'
import { getCurrentWindow } from '@tauri-apps/api/window'
import { ref, watch } from 'vue'

export type Theme = 'light' | 'dark' | 'system'

const saved = localStorage.getItem('theme')
/** Light unless the user asks for something else. */
export const theme = ref<Theme>(saved === 'dark' || saved === 'system' ? saved : 'light')

const windowsIsDark = matchMedia('(prefers-color-scheme: dark)')
function draw() {
  const isDark = theme.value === 'dark' || (theme.value === 'system' && windowsIsDark.matches)
  document.documentElement.dataset.theme = isDark ? 'dark' : 'light'
}

async function apply() {
  draw()
  // The title bar too. Null follows Windows, and only then does the question above get Windows' own answer.
  if (isTauri()) await getCurrentWindow().setTheme(theme.value === 'system' ? null : theme.value).catch(() => {})
  draw()
}

windowsIsDark.addEventListener('change', draw)
watch(theme, (value) => {
  localStorage.setItem('theme', value)
  void apply()
})
void apply()
