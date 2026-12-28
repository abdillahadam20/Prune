/** The days the site dresses up for the new year, the same as in the app. */
export function isNewYearTime(date: Date) {
  const month = date.getMonth() + 1, day = date.getDate()
  return (month === 12 && day >= 27) || (month === 1 && day <= 5)
}

/** The year being welcomed, or null. Asked in the browser, because the pages are made long before they are read. */
export function useNewYear() {
  const year = ref<number | null>(null)
  onMounted(() => {
    const now = new Date()
    if (isNewYearTime(now)) year.value = now.getFullYear() + (now.getMonth() === 11 ? 1 : 0)
  })
  return year
}
