import { ref, watch } from 'vue'

export type Language = 'en' | 'id'

const saved = localStorage.getItem('language')
/** Follows Windows until the user picks one. */
export const language = ref<Language>(saved === 'en' || saved === 'id' ? saved : navigator.language.startsWith('id') ? 'id' : 'en')

watch(language, (value) => {
  localStorage.setItem('language', value)
  document.documentElement.lang = value
})
document.documentElement.lang = language.value

/** Both languages side by side, so a text can never be missing in one of them. */
export const tr = (english: string, indonesian: string) => (language.value === 'id' ? indonesian : english)

/** "1 task", "3 tasks", "3 pekerjaan". */
export const counted = (count: number, english: string, indonesian: string) =>
  `${count} ${tr(count === 1 ? english : `${english}s`, indonesian)}`

const locale = () => (language.value === 'id' ? 'id-ID' : 'en-US')
const number = (value: number, digits = 1) =>
  value.toLocaleString(locale(), { minimumFractionDigits: digits, maximumFractionDigits: digits })

/** Upper and lower case, and both slashes, mean the same folder on Windows. */
export const sameFolder = (a: string | null | undefined, b: string | null | undefined) =>
  !!a && !!b && a.replaceAll('\\', '/').toLowerCase() === b.replaceAll('\\', '/').toLowerCase()

/** Counted like Windows does, 1024 to the next step, so the numbers match File Explorer. */
export function gigabytes(bytes: number) {
  if (bytes === 0) return '0 GB'
  // Below 0.1 GB the decimal would round to a misleading "0.0 GB".
  if (bytes < 107_374_182) return `${number(Math.max(bytes / 1_048_576, 1), 0)} MB`
  return `${number(bytes / 1_073_741_824)} GB`
}

export const memory = (bytes: number, digits = 1) => number(bytes / 1_073_741_824, digits)

/** "640 MB", "1.2 GB": what one app takes. */
export const appMemory = (bytes: number) => bytes >= 1_073_741_824 ? `${memory(bytes)} GB` : `${number(bytes / 1_048_576, 0)} MB`

export const today = () => new Date().toLocaleDateString(locale(), { weekday: 'long', day: 'numeric', month: 'long' })

/** "12 March 2024 at 09:15", the way the Mac writes a commit's date. */
export const stamp = (seconds: number) => new Date(seconds * 1000).toLocaleString(locale(), { dateStyle: 'long', timeStyle: 'short' })

/** "12 March 2024". */
export const date = (seconds: number) => new Date(seconds * 1000).toLocaleDateString(locale(), { dateStyle: 'long' })

/** "March 2024". */
export const month = (seconds: number) => new Date(seconds * 1000).toLocaleDateString(locale(), { month: 'long', year: 'numeric' })

/** "3 days ago", "3 hari lalu". */
export function ago(seconds: number) {
  const passed = Math.max(Date.now() / 1000 - seconds, 0)
  const steps: [Intl.RelativeTimeFormatUnit, number][] = [['year', 31_536_000], ['month', 2_592_000], ['week', 604_800], ['day', 86_400], ['hour', 3600], ['minute', 60]]
  const [unit, length] = steps.find(([, length]) => passed >= length) ?? ['second', 1]
  return new Intl.RelativeTimeFormat(locale()).format(-Math.floor(passed / length), unit).replace(' yang lalu', ' lalu')
}

/** "09:15". */
export const clock = (seconds: number) => new Date(seconds * 1000).toLocaleTimeString(locale(), { timeStyle: 'short' })

/** "Today", "Monday 3 June", and with the year for an older one. Takes milliseconds. */
export function dayName(day: number) {
  const date = new Date(day)
  const daysAgo = Math.round((new Date().setHours(0, 0, 0, 0) - day) / 86_400_000)
  if (daysAgo === 0) return tr('Today', 'Hari ini')
  if (daysAgo === 1) return tr('Yesterday', 'Kemarin')
  const isThisYear = date.getFullYear() === new Date().getFullYear()
  return date.toLocaleDateString(locale(), { day: 'numeric', month: 'long', ...(isThisYear ? { weekday: 'long' } : { year: 'numeric' }) })
}
