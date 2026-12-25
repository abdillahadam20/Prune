export type Tint = 'ink' | 'dim' | 'faint' | 'track' | 'green' | 'amber' | 'red' | 'blue' | 'violet' | 'teal' | 'brown'

/** A colour of the theme for a style, lighter when `strength` is below 1. */
export const color = (tint: Tint, strength = 1) =>
  strength >= 1 ? `var(--color-${tint})` : `color-mix(in srgb, var(--color-${tint}) ${Math.round(strength * 100)}%, transparent)`
