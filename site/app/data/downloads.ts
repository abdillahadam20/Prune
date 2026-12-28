// Every download the site offers, in one place. Add a system here and nowhere else.
export type System = 'mac' | 'windows' | 'linux'

export type DownloadFile = {
  // A text key in i18n, for example download.mac.
  label: string
  href: string
}

export type Platform = {
  system: System
  // A text key in i18n, for example download.macName.
  name: string
  files: DownloadFile[]
}

export const releasesUrl = 'https://github.com/abdillahadam20/Prune/releases'
export const releasesApi = 'https://api.github.com/repos/abdillahadam20/Prune/releases?per_page=100'

// One file runs on both Apple silicon and Intel. Browsers do not say which chip.
export const macFile = `${releasesUrl}/latest/download/Prune.dmg`

// Always in the same release as the dmg, under exactly this name.
export const windowsFile = `${releasesUrl}/latest/download/Prune-Setup.exe`

export const debFile = `${releasesUrl}/latest/download/Prune.deb`
export const appImageFile = `${releasesUrl}/latest/download/Prune.AppImage`

export const downloads: Platform[] = [
  { system: 'mac', name: 'download.macName', files: [{ label: 'download.mac', href: macFile }] },
  { system: 'windows', name: 'download.windows', files: [{ label: 'download.forWindows', href: windowsFile }] },
  { system: 'linux', name: 'download.linux', files: [{ label: 'download.deb', href: debFile }, { label: 'download.appImage', href: appImageFile }] },
]
