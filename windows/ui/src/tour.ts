import { ref } from 'vue'
import { tr } from './language'
import { go, scanSystem, state, type Section } from './state'

/** A short walk past the parts that matter most. Each stop is found by its `data-tour`. */
export const stops: { id: string; section: Section; title: () => string; text: () => string }[] = [
  { id: 'menu', section: 'overview', title: () => tr('Everything is up here', 'Semua menu ada di sini'), text: () => tr('Clean, Optimize, Uninstall and more. Hold the mouse over an icon to see its name.', 'Ada Bersihkan, Optimalkan, Uninstall, dan lainnya. Arahkan mouse ke ikon untuk melihat namanya.') },
  { id: 'scan', section: 'overview', title: () => tr('Scan whenever you like', 'Pindai kapan saja'), text: () => tr('Prune looks at your PC again. A scan only looks, it never deletes anything.', 'Prune memeriksa PC kamu lagi. Memindai cuma melihat, tidak ada yang dihapus.') },
  { id: 'clean', section: 'overview', title: () => tr('A good place to start', 'Mulai dari sini dulu'), text: () => tr('Temporary files and finished work that can safely go. Click the card to see what is in it.', 'Isinya file sementara dan pekerjaan selesai yang aman dihapus. Klik kartunya untuk melihat daftarnya.') },
  { id: 'folders', section: 'work', title: () => tr('Tidy up a folder', 'Rapikan isi folder'), text: () => tr('Open Downloads or any other folder. Prune sorts what is in it into groups, so you need not check files one by one.', 'Buka Downloads atau folder lain. Isinya sudah dikelompokkan Prune, jadi kamu tidak perlu cek file satu-satu.') },
  { id: 'plan', section: 'work', title: () => tr('You always decide', 'Keputusan tetap di kamu'), text: () => tr('What you tick is added up here. Prune shows the list and asks before anything goes.', 'Yang kamu centang dijumlahkan di sini. Prune selalu menampilkan daftarnya dan bertanya dulu sebelum menghapus.') },
  { id: 'settings', section: 'overview', title: () => tr('Need this again?', 'Mau lihat lagi?'), text: () => tr('This tour, dark mode and the language are in the settings.', 'Tur ini, mode gelap, dan pilihan bahasa ada di pengaturan.') },
]
/** Null when no tour runs. */
export const tour = ref<number | null>(null)

/** The next stop, or the end after the last one. */
export function showTour(index: number | null) {
  const stop = index === null ? undefined : stops[index]
  go(stop?.section ?? 'overview')
  tour.value = stop ? index : null
}

/** The very first scan, and then the tour, unless the user went to another screen meanwhile. */
export async function firstScan() {
  await scanSystem()
  if (state.section === 'overview') showTour(0)
}
