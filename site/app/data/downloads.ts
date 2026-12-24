// Every download the site offers, in one place. Add a system here and nowhere else.
export type System = 'mac' | 'windows' | 'linux'

export type DownloadFile = {
  // A text key in i18n, for example download.silicon.
  label: string
  href: string
}

export type Platform = {
  system: System
  // A text key in i18n, for example download.macName.
  name: string
  available: boolean
  files: DownloadFile[]
}

export const releasesUrl = 'https://github.com/abdillahadam20/Prune/releases'
export const releasesApi = 'https://api.github.com/repos/abdillahadam20/Prune/releases?per_page=100'

// One file runs on both Apple silicon and Intel. Browsers do not say which chip.
export const macFile = `${releasesUrl}/latest/download/Prune.dmg`

// Always in the same release as the dmg, under exactly this name.
export const windowsFile = `${releasesUrl}/latest/download/Prune-Setup.exe`

export const downloads: Platform[] = [
  {
    system: 'mac',
    name: 'download.macName',
    available: true,
    files: [
      { label: 'download.silicon', href: macFile },
      { label: 'download.intel', href: macFile },
    ],
  },
  { system: 'windows', name: 'download.windows', available: true, files: [{ label: 'download.windowsVersions', href: windowsFile }] },
  { system: 'linux', name: 'download.linux', available: false, files: [] },
]
