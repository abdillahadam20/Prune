import { computed, ref, watch } from 'vue'

export type Season = 'christmas' | 'newYear'

/** The days on which Prune dresses up a little, the same as on the Mac. */
export function seasonOn(date: Date): Season | null {
  const month = date.getMonth() + 1, day = date.getDate()
  if (month === 12 && day >= 15) return day <= 26 ? 'christmas' : 'newYear'
  return month === 1 && day <= 5 ? 'newYear' : null
}

/** Until the user turns it off in the settings. */
export const dressesUp = ref(localStorage.getItem('dressesUp') !== 'no')
watch(dressesUp, (value) => localStorage.setItem('dressesUp', value ? 'yes' : 'no'))
export const season = computed(() => dressesUp.value ? seasonOn(new Date()) : null)
