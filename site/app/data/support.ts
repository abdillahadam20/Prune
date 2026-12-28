import type { Component } from 'vue'
import { Coffee, Heart } from '@lucide/vue'

export const repoUrl = 'https://github.com/abdillahadam20/Prune'

export type SupportWay = { text: string, note: string, href: string, icon: Component }

/** Saweria is for people in Indonesia, so it comes first there and last elsewhere. */
export function supportWays(locale: string): SupportWay[] {
  const ways = [
    { text: 'GitHub Sponsors', note: 'support.sponsors', href: 'https://github.com/sponsors/abdillahadam20', icon: Heart },
    { text: 'Saweria', note: 'support.saweria', href: 'https://saweria.co/adamabdillah20', icon: Coffee },
  ]
  return locale === 'id' ? ways.reverse() : ways
}
