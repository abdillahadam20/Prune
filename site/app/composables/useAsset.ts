// Builds a URL for a file in public/, so it works with '/' and with '/Prune/'.
export function useAsset(path: string): string {
  const base = useRuntimeConfig().app.baseURL
  return (base.endsWith('/') ? base : base + '/') + path.replace(/^\/+/, '')
}

// An absolute address for the same file, for sharing tags.
export function useAbsolute(path: string): string {
  const site = useRuntimeConfig().public.siteUrl
  return new URL(useAsset(path), site).toString()
}
