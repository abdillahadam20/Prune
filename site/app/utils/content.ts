/**
 * The guide and the blog live in one collection per language, so a page asks
 * for the collection of the language it is in.
 */

const guideFields = ['path', 'title', 'section', 'order'] as const
const postFields = ['path', 'title', 'description', 'date', 'image', 'lead', 'tags'] as const

/** Every guide page, start page first. */
export function guideList(lang: string) {
  return lang === 'id'
    ? queryCollection('guide_id').select(...guideFields).order('order', 'ASC').all()
    : queryCollection('guide_en').select(...guideFields).order('order', 'ASC').all()
}

/** One guide page, by its address without the language prefix, such as /guide/git. */
export function guidePage(lang: string, path: string) {
  return lang === 'id'
    ? queryCollection('guide_id').path(path).first()
    : queryCollection('guide_en').path(path).first()
}

/** Every blog post, newest first. */
export function postList(lang: string) {
  return lang === 'id'
    ? queryCollection('blog_id').select(...postFields).order('date', 'DESC').all()
    : queryCollection('blog_en').select(...postFields).order('date', 'DESC').all()
}

/** One blog post, by its address without the language prefix, such as /blog/hello. */
export function postPage(lang: string, path: string) {
  return lang === 'id'
    ? queryCollection('blog_id').path(path).first()
    : queryCollection('blog_en').path(path).first()
}

/** Privacy or Terms, by its address without the language prefix. */
export function legalPage(lang: string, path: string) {
  return lang === 'id'
    ? queryCollection('legal_id').path(path).first()
    : queryCollection('legal_en').path(path).first()
}
