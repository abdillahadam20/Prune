<script setup lang="ts">
import { PackageX, Power, Trash2 } from 'lucide-vue-next'
import { computed, onMounted, ref } from 'vue'
import type { DockerThing } from '../api'
import { appMemory, counted, gigabytes, tr } from '../language'
import { isDisk, isDocker, state, total, type PlanItem } from '../state'
import { folderName, reason } from '../wording'
import AskDialog from './AskDialog.vue'

const props = defineProps<{ items: PlanItem[] }>()
defineEmits<{ cancel: []; confirm: [isPermanent: boolean] }>()

/** The Recycle Bin unless the user says otherwise, because this work may exist nowhere else. */
const isPermanent = ref(false)
const openTasks = computed(() => props.items.filter((item) => item.isOpenTask))
const ownWork = computed(() => openTasks.value.filter((item) => !item.file))
const files = computed(() => openTasks.value.filter((item) => item.file))
const looseNames = computed(() => openTasks.value.filter((item) => item.folder?.isLoose).map((item) => folderName(item.path)).join(', '))
/** What makes each kind of picked work worth a second look. */
const cautions = computed(() => [
  ...(openTasks.value.some((item) => item.work) ? [tr('Branches stay. What is not committed, is on no branch, or is ignored by git, such as .env, may exist only here.', 'Branch tetap disimpan. Yang belum di-commit, tidak ada di branch mana pun, atau diabaikan git seperti .env, bisa jadi cuma ada di sini.')] : []),
  ...(openTasks.value.some((item) => item.folder) ? [tr('Folders are not in git, so their files may exist only here.', 'Folder tidak ada di git, jadi isinya bisa jadi cuma ada di sini.')] : []),
  ...(looseNames.value ? [tr(`Of the loose files, only the files directly in ${looseNames.value} go. The folder itself and the folders in it stay.`, `Untuk file lepas, yang dihapus hanya file yang langsung ada di ${looseNames.value}. Foldernya dan folder lain di dalamnya tetap ada.`)] : []),
])
const ways = computed(() => [
  { value: false, name: tr('Move to the Recycle Bin', 'Pindahkan ke Recycle Bin'), note: tr('You can put it back. The space is free once you empty the bin.', 'Masih bisa dikembalikan. Ruang disk kembali setelah Recycle Bin dikosongkan.') },
  { value: true, name: tr('Delete for good', 'Hapus permanen'), note: tr('Frees the space now. It cannot be undone.', 'Ruang disk langsung kembali. Tidak bisa dibatalkan.') },
])

const things = (kind: DockerThing['kind']) => props.items.filter((item) => item.thing?.kind === kind)
/** What nothing brings back comes first, where nobody has to scroll for it. */
const pickedThings = computed(() => [
  { title: tr('Docker volumes, picked by you', 'Volume Docker, pilihanmu'), items: things('volume'), isWarning: true,
    note: tr('A volume can hold a database or uploaded files. Once deleted, nothing brings it back.', 'Volume bisa berisi database atau file upload. Setelah dihapus, tidak bisa dikembalikan.') },
  { title: tr('Docker containers, picked by you', 'Container Docker, pilihanmu'), items: things('container'), isWarning: false,
    note: tr('What was changed inside them is gone for good. Their volumes stay.', 'Yang diubah di dalamnya hilang permanen. Volume-nya tetap ada.') },
  { title: tr('Docker images, picked by you', 'Image Docker, pilihanmu'), items: things('image'), isWarning: false,
    note: tr('Deleted for good. Docker downloads them again when needed, but one you built yourself has to be built again.', 'Dihapus permanen. Docker mengunduhnya lagi saat butuh, tapi image buatanmu sendiri harus di-build ulang.') },
].filter((group) => group.items.length))
const groups = computed(() => [
  {
    title: tr('Finished tasks', 'Pekerjaan selesai'), items: props.items.filter((item) => item.work && !item.isOpenTask), isUninstall: false,
    note: tr('The copy and its branch are deleted for good. They do not go to the Recycle Bin.', 'Salinan dan branch-nya dihapus permanen, tidak masuk ke Recycle Bin.'),
  },
  {
    title: tr('Temporary files', 'File sementara'), items: props.items.filter((item) => !item.work && !item.isOpenTask && isDisk(item) && !isDocker(item) && !item.thing), isUninstall: false,
    note: tr('Deleted for good, not to the Recycle Bin. Apps make them again when they need them.', 'Dihapus permanen, tidak masuk ke Recycle Bin. App membuatnya lagi saat butuh.'),
  },
  {
    title: 'Docker', items: props.items.filter(isDocker), isUninstall: false,
    note: tr('Docker deletes this for good. The next build takes longer once.', 'Docker menghapusnya permanen. Build berikutnya lebih lama, sekali saja.'),
  },
  {
    title: 'Uninstall', items: props.items.filter((item) => item.uninstall), isUninstall: true,
    note: tr("Each app's own uninstaller opens and asks its questions. Windows may ask for permission. This cannot be undone: to have the app back you install it again.",
      'Uninstaller bawaan tiap app akan terbuka dan bertanya sendiri. Windows bisa meminta izin. Ini tidak bisa dibatalkan: kalau mau app-nya lagi, kamu harus memasangnya ulang.'),
  },
  {
    title: tr('Apps to close', 'App yang ditutup'), items: props.items.filter((item) => item.app), isUninstall: false,
    note: tr('They close the normal way. An app may ask you to save first.', 'Ditutup dengan cara biasa. App bisa meminta kamu menyimpan dulu.'),
  },
].filter((group) => group.items.length))
const deleted = computed(() => props.items.filter((item) => isDisk(item) && (!item.isOpenTask || isPermanent.value)))
const binned = computed(() => isPermanent.value ? [] : openTasks.value)
const uninstalls = computed(() => props.items.filter((item) => item.uninstall))
/** The folders the apps would leave behind, biggest first. */
const leftovers = computed(() => uninstalls.value.flatMap(({ uninstall }) => uninstall!.leftovers.map((path, index) => ({ path, bytes: uninstall!.leftoverSizes[index] ?? 0 }))).sort((a, b) => b.bytes - a.bytes))
onMounted(() => state.keptLeftovers.clear())
function toggleLeftover(path: string) { if (!state.keptLeftovers.delete(path)) state.keptLeftovers.add(path) }
const openUninstalls = computed(() => uninstalls.value.filter((item) => item.uninstall!.isRunning))
const openNote = computed(() => {
  const names = openUninstalls.value.map((item) => item.name).join(', ')
  return tr(`Prune first closes ${names}, the normal way. Save your work there. If it does not close, it is not uninstalled.`,
    `Prune menutup ${names} dulu dengan cara biasa. Simpan dulu pekerjaanmu di sana. Kalau tidak mau tertutup, uninstall-nya dilewati.`)
})
const isDestructive = computed(() => deleted.value.length + binned.value.length + uninstalls.value.length > 0)
const title = computed(() => {
  const close = props.items.filter((item) => item.app).length
  const steps = [...(deleted.value.length ? [tr('delete ', 'hapus ') + gigabytes(total(deleted.value))] : []),
    ...(binned.value.length ? [tr(`move ${gigabytes(total(binned.value))} to the Recycle Bin`, `pindahkan ${gigabytes(total(binned.value))} ke Recycle Bin`)] : []), ...(close ? [tr('close ', 'tutup ') + counted(close, 'app', 'app')] : []),
    ...(uninstalls.value.length ? ['uninstall ' + counted(uninstalls.value.length, 'app', 'app')] : [])]
  const text = steps.length > 1 ? steps.slice(0, -1).join(', ') + tr(' and ', ' dan ') + steps.at(-1) : steps.join('')
  return `${text.charAt(0).toUpperCase()}${text.slice(1)}?`
})
const action = computed(() => deleted.value.length ? tr('Delete now', 'Hapus sekarang') : binned.value.length ? tr('Move to bin', 'Pindahkan')
  : uninstalls.value.length ? tr('Uninstall now', 'Uninstall sekarang') : tr('Close apps', 'Tutup app'))
</script>

<template>
  <AskDialog :icon="deleted.length + binned.length ? Trash2 : uninstalls.length ? PackageX : Power" :title="title" :action="action" :is-destructive="isDestructive" @cancel="$emit('cancel')" @confirm="$emit('confirm', isPermanent)">
    <div class="mt-3.5 max-h-[460px] space-y-[18px] overflow-y-auto">
      <section v-for="group in pickedThings" :key="group.title">
        <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ group.title }}</h3>
        <div v-for="item in group.items" :key="item.id" class="mt-2 flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ item.thing!.bytes === null ? '?' : gigabytes(item.bytes) }}</span></div>
        <p class="mt-2 text-[12.5px]" :class="{ 'font-medium text-amber': group.isWarning }">{{ group.note }}</p>
      </section>
      <section v-if="openTasks.length">
        <h3 v-if="ownWork.length" class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ tr('Your work, picked by you', 'Pekerjaan yang kamu pilih sendiri') }}</h3>
        <div v-for="item in ownWork" :key="item.id" class="mt-2">
          <div class="flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ gigabytes(item.bytes) }}</span></div>
          <p class="text-[12.5px] text-amber">{{ item.work ? reason(item.work) : item.path }}</p>
        </div>
        <p v-for="caution in cautions" :key="caution" class="mt-2 text-[12.5px]">{{ caution }}</p>
        <template v-if="files.length">
          <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink" :class="{ 'mt-[18px]': ownWork.length }">{{ tr('Files and folders you ticked', 'File dan folder yang kamu centang') }}</h3>
          <div v-for="item in files" :key="item.id" class="mt-2 flex justify-between gap-3" :title="item.path"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ gigabytes(item.bytes) }}</span></div>
          <p class="mt-2 text-[12.5px]">{{ tr('Folders go with everything in them. Files here may exist nowhere else.', 'Folder terhapus beserta seluruh isinya. File di sini bisa jadi tidak ada di tempat lain.') }}</p>
        </template>
        <label v-for="way in ways" :key="String(way.value)" class="mt-2 flex gap-2.5 rounded-[10px] p-3" :class="isPermanent === way.value ? 'bg-accent/8' : 'bg-paper'">
          <input v-model="isPermanent" type="radio" name="way" :value="way.value" class="mt-0.5 size-4 shrink-0 accent-brand" />
          <span><span class="block font-semibold text-ink">{{ way.name }}</span><span class="block text-[12.5px]">{{ way.note }}</span></span>
        </label>
      </section>
      <section v-for="group in groups" :key="group.title">
        <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ group.title }}</h3>
        <div v-for="item in group.items" :key="item.id" class="mt-2 flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ item.app ? appMemory(item.bytes) : item.bytes || !item.uninstall ? gigabytes(item.bytes) : '?' }}</span></div>
        <p class="mt-2 text-[12.5px]">{{ group.note }}</p>
        <div v-if="group.isUninstall && openUninstalls.length" class="mt-2 flex items-start gap-2.5 rounded-[10px] bg-paper p-3 text-[12.5px]">
          <Power :size="14" class="mt-px shrink-0" /><span>{{ openNote }}</span>
        </div>
        <template v-if="group.isUninstall && leftovers.length">
          <h3 class="mt-[18px] border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ tr('Files they leave behind', 'File yang ditinggalkan') }}</h3>
          <label v-for="folder in leftovers" :key="folder.path" class="mt-2.5 flex cursor-pointer items-start gap-2.5">
            <input type="checkbox" class="mt-0.5 size-4 shrink-0 accent-brand" :checked="!state.keptLeftovers.has(folder.path)" @change="toggleLeftover(folder.path)" />
            <span class="min-w-0 flex-1 text-[12.5px] break-all text-ink">{{ folder.path }}</span><span class="shrink-0 tabular-nums">{{ gigabytes(folder.bytes) }}</span>
          </label>
          <p class="mt-2 text-[12.5px]">{{ tr('Settings and data of the app. What is ticked goes to the Recycle Bin once the app is gone. Take the tick off if you want to install it again later.', 'Isinya pengaturan dan data app. Yang dicentang dipindah ke Recycle Bin setelah app-nya hilang. Lepas centangnya kalau nanti mau memasangnya lagi.') }}</p>
        </template>
      </section>
    </div>
  </AskDialog>
</template>
