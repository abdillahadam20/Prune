import { onBeforeUnmount, reactive, watch, type Ref } from 'vue'

/** The room an element has, in pixels, kept up to date while the window changes. It may show up later. */
export function useSize(element: Readonly<Ref<HTMLElement | null>>) {
  const size = reactive({ width: 0, height: 0 })
  const observer = new ResizeObserver(([entry]) => { if (entry) Object.assign(size, { width: entry.contentRect.width, height: entry.contentRect.height }) })
  watch(element, (now) => {
    observer.disconnect()
    if (now) observer.observe(now)
  }, { flush: 'post', immediate: true })
  onBeforeUnmount(() => observer.disconnect())
  return size
}
