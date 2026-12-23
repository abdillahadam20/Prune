/**
 * Title, sharing tags and the breadcrumb list of one guide page.
 */
export function useGuideSeo({ title, description, path }: { title: string, description: string, path: string }) {
  const { t } = useI18n()
  const localePath = useLocalePath()
  const home = useAbsolute('/')
  const guide = useAbsolute(localePath('/guide'))
  const url = usePageUrl()

  usePageSeo({ title: t('meta.guideTitle', { title }), description })

  useJsonLd(() => ({
    '@context': 'https://schema.org',
    '@type': 'BreadcrumbList',
    itemListElement: [
      { '@type': 'ListItem', position: 1, name: t('breadcrumb.home'), item: home },
      { '@type': 'ListItem', position: 2, name: t('nav.guide'), item: guide },
      ...(path === '/guide'
        ? []
        : [{ '@type': 'ListItem', position: 3, name: title, item: url.value }]),
    ],
  }))
}
