import { reactive } from 'vue'
import type { FeedbackKind } from './api'

/** Kept outside the dialog, so closing it by accident loses nothing. */
export const feedback = reactive({ kind: null as FeedbackKind | null, text: '', email: '', stars: null as number | null })
