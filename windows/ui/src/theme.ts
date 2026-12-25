import { isTauri } from '@tauri-apps/api/core'
import { getCurrentWindow } from '@tauri-apps/api/window'
import { ref, watch } from 'vue'

export type Theme = 'light' | 'dark' | 'system'

const saved = localStorage.getItem('theme')
/** Light unless the user asks for something else. */
export const theme = ref<Theme>(saved === 'dark' || saved === 'system' ? saved : 'light')

const offered = localStorage.getItem('glassOffer')
/** A see-through look, on top of light or dark. */
export const glass = ref(localStorage.getItem('glass') === 'yes')
/** Asks once whether the user wants to try it, and then whether to keep it. */
export const glassOffer = ref<'ask' | 'trying' | 'done'>(offered === 'trying' || offered === 'done' ? offered : 'ask')

export function answerGlass(isYes: boolean) {
  glassOffer.value = glassOffer.value === 'ask' && isYes ? 'trying' : 'done'
  glass.value = isYes
}
/** Whoever finds the switch in the settings need not be asked any more. */
export function chooseGlass(isOn: boolean) {
  glassOffer.value = 'done'
  glass.value = isOn
}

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

watch(glassOffer, (value) => localStorage.setItem('glassOffer', value))
watch(glass, (isOn) => {
  localStorage.setItem('glass', isOn ? 'yes' : 'no')
  document.documentElement.toggleAttribute('data-glass', isOn)
}, { immediate: true })

windowsIsDark.addEventListener('change', draw)
watch(theme, (value) => {
  localStorage.setItem('theme', value)
  void apply()
})
void apply()
