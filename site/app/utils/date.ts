/** A front matter date such as 2026-01-31, written out in the page's language. */
export function formatDate(value: string, lang: string) {
  const date = new Date(`${value}T00:00:00Z`)
  return new Intl.DateTimeFormat(lang === 'id' ? 'id-ID' : 'en-GB', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'UTC',
  }).format(date)
}
