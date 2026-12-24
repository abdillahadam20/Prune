/** Where one tile sits in the map, in pixels. */
export interface Tile { x: number; y: number; width: number; height: number }

/**
 * A squarified treemap: every value gets area in proportion, and each tile is kept as close to a
 * square as the room allows. Values must be above zero.
 */
export function tiles(values: number[], width: number, height: number): Tile[] {
  const total = values.reduce((sum, value) => sum + value, 0)
  if (total <= 0 || width <= 0 || height <= 0) return []
  const scale = (width * height) / total
  const out: Tile[] = []
  let x = 0
  let y = 0
  let roomWidth = width
  let roomHeight = height
  let rest = values.map((value) => value * scale)
  while (rest.length) {
    const side = Math.min(roomWidth, roomHeight)
    const row: number[] = []
    while (rest.length) {
      const first = rest[0] as number
      if (row.length && worst([...row, first], side) > worst(row, side)) break
      row.push(first)
      rest = rest.slice(1)
    }
    const sum = row.reduce((all, value) => all + value, 0)
    if (!sum) break
    // The row lies along the shorter side and takes the whole of it.
    if (roomWidth >= roomHeight) {
      const column = Math.min(sum / roomHeight, roomWidth)
      let top = 0
      for (const value of row) {
        const height_ = roomHeight * (value / sum)
        out.push({ x, y: y + top, width: column, height: height_ })
        top += height_
      }
      x += column
      roomWidth = Math.max(roomWidth - column, 0)
    } else {
      const rowHeight = Math.min(sum / roomWidth, roomHeight)
      let left = 0
      for (const value of row) {
        const width_ = roomWidth * (value / sum)
        out.push({ x: x + left, y, width: width_, height: rowHeight })
        left += width_
      }
      y += rowHeight
      roomHeight = Math.max(roomHeight - rowHeight, 0)
    }
  }
  return out
}

/** As many of the values, biggest first, as fit with a readable tile each. The others share the last one. */
export function arrange(values: number[], width: number, height: number, limit: { most: number; width: number; height: number; slack?: number }) {
  const total = values.reduce((sum, value) => sum + value, 0)
  for (let count = Math.min(values.length, limit.most); ; count--) {
    let rest = values.slice(count).reduce((sum, value) => sum + value, 0)
    // A sliver says nothing; the folder's own page still lists everything.
    if (rest < total * (limit.slack ?? 0)) rest = 0
    const spots = tiles([...values.slice(0, count), ...(rest ? [rest] : [])], width, height)
    if (count <= 1 || spots.every((spot) => spot.width >= limit.width && spot.height >= limit.height)) return { count, rest, spots }
  }
}

/** The most stretched tile of a row: the lower, the more square every tile of it becomes. */
function worst(row: number[], side: number): number {
  const sum = row.reduce((all, value) => all + value, 0)
  const max = Math.max(...row)
  const min = Math.min(...row)
  return Math.max((side * side * max) / (sum * sum), (sum * sum) / (side * side * min))
}
