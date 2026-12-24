<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { computed, ref, shallowRef, watch } from 'vue'
import type { BranchLine } from '../../api'
import { git, selectCommit } from '../../git'
import { loadHistory, STEP, laneTint, tintOf, width, type History } from '../../history'
import { color } from '../../colors'
import { ago, clock, counted, dayName, tr } from '../../language'
import CommitRow from './CommitRow.vue'
import LaneGraph from './LaneGraph.vue'

/** The commits of one branch, or of all of them by day. Keyed by its project and branch. */
const props = defineProps<{ line: BranchLine | null }>()

const PAGE = 300
/** More rows than this scroll, and the push box then stays in sight below them. */
const FITTING = 6
const limit = ref(PAGE)
const history = shallowRef<History | null>(null)
const isLoading = ref(false)
const failed = ref(false)

let asked = 0
watch([() => props.line?.tip, () => props.line?.ahead, () => git.changes, limit], async () => {
  const repo = git.repo
  if (!repo) return
  const ask = ++asked
  isLoading.value = true
  const read = await loadHistory(repo, props.line, limit.value).catch(() => null)
  if (ask !== asked || repo !== git.repo) return
  history.value = read
  failed.value = !read
  isLoading.value = false
}, { immediate: true })
// The newest one is open until another is clicked.
watch([() => git.commit, history], () => { const first = history.value?.rows[0]; if (!git.commit && first) selectCommit(first.commit.hash) })

const tint = computed(() => props.line ? tintOf(props.line) : undefined)
const main = computed(() => git.copy?.mainBranch ?? 'main')
const lanes = computed(() => history.value ? width([...history.value.rows, ...(history.value.start ? [history.value.start] : [])]) : 1)
const remark = computed(() => {
  const { line } = props
  if (!line) return ''
  if (line.isMain) return tr('The version everything ends up in', 'Versi tempat semua pekerjaan digabung')
  return line.ahead ? counted(line.ahead, 'commit', 'commit') + tr(` that ${main.value} does not have`, ` yang belum ada di ${main.value}`) : tr(`Everything here is in ${main.value} too`, `Semua isinya sudah ada di ${main.value}`)
})
const time = (date: number, files: number | null) => props.line ? ago(date) + (files === null ? '' : ', ' + counted(files, 'file', 'file')) : clock(date)
/** Only the branch the folder is on can be pushed from here. */
const waiting = computed(() => props.line && props.line.name === git.copy?.branch && git.copy.remote !== null ? git.copy.ahead : 0)
</script>

<template>
  <div class="flex min-h-0 min-w-0 flex-col">
    <p v-if="!history && !failed" role="status" class="flex items-center gap-2.5 p-3 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading commits…', 'Membaca commit…') }}</p>
    <p v-else-if="!history?.rows.length" class="p-3 text-dim">{{ failed ? tr('Git cannot read this project.', 'Git tidak bisa membaca proyek ini.') : tr('No commits yet.', 'Belum ada commit.') }}</p>
    <template v-else>
      <header v-if="line" class="px-3 pb-2" :title="line.name"><h2 class="truncate text-[16px] font-bold">{{ line.name }}</h2><p class="truncate text-[13px] text-dim">{{ remark }}</p></header>
      <div class="min-h-0 overflow-y-auto" :class="history.rows.length > FITTING ? 'flex-1 pb-8' : 'shrink pb-4'">
        <template v-for="entry in history.entries" :key="'row' in entry ? entry.row.commit.hash : entry.day">
          <CommitRow v-if="'row' in entry" :row="entry.row" :lanes="lanes" :tint="tint" :time="time(entry.row.commit.date, entry.row.commit.fileCount)" :is-selected="entry.row.commit.hash === git.commit" @click="selectCommit(entry.row.commit.hash)" />
          <h3 v-else class="flex h-9 items-center gap-2.5 px-3 text-[13px] font-bold">
            <svg :width="lanes * STEP" height="36" class="shrink-0 overflow-hidden" aria-hidden="true"><path v-for="lane in entry.through" :key="lane" :d="`M ${(lane + 0.5) * STEP} 0 V 36`" :stroke="color(laneTint(lane))" stroke-width="2" /></svg>{{ dayName(entry.day) }}
          </h3>
        </template>
        <button v-if="history.start" type="button" :title="history.start.commit.subject" class="flex h-[60px] w-full items-center gap-2.5 rounded-[10px] px-3 text-left" :class="history.start.commit.hash === git.commit ? 'bg-selected/75' : 'hover:bg-rail'" @click="selectCommit(history.start.commit.hash)">
          <LaneGraph :graph="history.start.graph" :lanes="lanes" :height="60" tint="green" />
          <span class="min-w-0"><span class="block truncate text-[13.5px] font-semibold text-accent">{{ tr(`Continues from ${main}`, `Lanjutan dari ${main}`) }}</span><span class="block truncate text-[12.5px] text-dim">{{ history.start.commit.subject }}, {{ ago(history.start.commit.date) }}</span></span>
        </button>
        <button v-if="history.hasMore" type="button" :disabled="isLoading" class="mx-auto my-5 block h-8 rounded-lg border border-line px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="limit += PAGE">{{ tr('Show older commits', 'Tampilkan commit yang lebih lama') }}</button>
      </div>
      <div v-if="waiting" class="mb-6 flex shrink-0 items-center gap-3 rounded-[14px] bg-amber/13 p-3.5">
        <div class="min-w-0 flex-1"><p class="text-[14px] font-semibold">{{ counted(waiting, 'commit', 'commit') + tr(' not pushed', ' belum di-push') }}</p><p class="text-[12.5px] text-dim">{{ tr('An open circle is only on this PC.', 'Lingkaran kosong baru ada di PC ini.') }}</p></div>
        <button type="button" :disabled="git.running !== null" class="h-[38px] rounded-[10px] bg-brand px-[18px] text-[14px] font-semibold text-white hover:bg-brand/90 disabled:opacity-45" @click="git.isAskingPush = true">Push</button>
      </div>
    </template>
  </div>
</template>
