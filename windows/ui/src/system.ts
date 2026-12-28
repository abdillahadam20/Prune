/** Which system this is. In a browser `?os=linux` shows the Linux version of the demo. */
export const isLinux = new URLSearchParams(location.search).get('os') === 'linux' || /Linux/.test(navigator.userAgent)

/** What parts a path here. */
export const slash = isLinux ? '/' : '\\'

/** For comparing only. On Windows upper and lower case, both slashes, and one at the end mean the same path; on Linux only the last. */
export const keyOf = (path: string) => isLinux ? path.replace(/\/+$/, '') : path.replaceAll('/', '\\').replace(/\\+$/, '').toLowerCase()

/** The texts are written for Windows. These are the names that Linux has for the same things. */
const names: [RegExp, string][] = [
  [/Recycle Bin/g, 'Trash'], [/the bin\b/g, 'the Trash'], [/File Explorer/g, 'Files'], [/Page file/g, 'Swap'], [/page file/g, 'swap'], [/Windows/g, 'Linux'],
]
export const forThisSystem = (text: string) => isLinux ? names.reduce((text, [name, own]) => text.replace(name, own), text) : text
