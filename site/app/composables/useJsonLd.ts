import type { MaybeRefOrGetter } from 'vue'

/**
 * Structured data for search engines, as JSON-LD. Pass null to leave it out,
 * for example on a page that shows nothing yet.
 */
export function useJsonLd(data: MaybeRefOrGetter<Record<string, unknown> | null>) {
  const json = computed(() => {
    const value = typeof data === 'function' ? (data as () => Record<string, unknown> | null)() : unref(data)
    return value ? JSON.stringify(value) : null
  })

  useHead({
    script: computed(() =>
      json.value ? [{ type: 'application/ld+json', innerHTML: json.value, key: 'json-ld' }] : [],
    ),
  })
}
