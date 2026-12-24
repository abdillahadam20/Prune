<script setup lang="ts">
import { ArrowDown, ArrowUp, CircleDot, GitPullRequestArrow, History } from 'lucide-vue-next'
import { computed } from 'vue'
import { gitOpenRequest } from '../../api'
import { git, push, update } from '../../git'
import { counted, tr } from '../../language'
import AskDialog from '../AskDialog.vue'
import ToolCards from '../ToolCards.vue'

/** The row of things to do with this folder. Two switch the view below; the rest act right away. */
type Card = 'changes' | 'history' | 'update' | 'push' | 'request'
const cards = computed(() => {
  const { copy } = git
  const isFree = git.running === null
  const hasRemote = !!copy && copy.remote !== null && copy.branch !== null
  const main = copy?.mainBranch ?? 'main'
  return [
    { id: 'changes' as Card, icon: CircleDot, title: 'Commit', note: tr('save the changed files', 'simpan file yang berubah'), value: copy ? String(copy.files.length) : undefined, isEnabled: isFree },
    { id: 'history' as Card, icon: History, title: 'History', note: tr('every commit so far', 'semua commit'), isEnabled: isFree },
    { id: 'update' as Card, icon: ArrowDown, title: 'Pull', note: tr('get what is new', 'ambil yang baru dari server'), value: copy?.behind ? String(copy.behind) : undefined, isEnabled: isFree && hasRemote },
    { id: 'push' as Card, icon: ArrowUp, title: 'Push', note: tr('send commits to the server', 'kirim commit ke server'), value: copy?.ahead ? String(copy.ahead) : undefined, isEnabled: isFree && hasRemote && copy.ahead > 0 },
    { id: 'request' as Card, icon: GitPullRequestArrow, title: 'Pull request', note: tr(`ask to join ${main}`, `minta digabung ke ${main}`), isEnabled: isFree && hasRemote && copy.canRequest && copy.isPublished && copy.ahead === 0 && copy.branch !== copy.mainBranch },
  ]
})
const selected = computed<Card>({
  get: () => git.tab,
  set: (card) => {
    if (card === 'changes' || card === 'history') git.tab = card
    else if (card === 'update') void update()
    else if (card === 'push') git.isAskingPush = true
    else if (git.folder) gitOpenRequest(git.folder).catch(() => { git.notice = { kind: 'problem', text: tr('The page could not be opened.', 'Halamannya tidak bisa dibuka.') } })
  },
})

const question = computed(() => {
  const commits = counted(git.copy?.ahead ?? 0, 'commit', 'commit')
  const target = `${git.copy?.remote}/${git.copy?.branch}`
  return tr(`Push ${commits} to ${target}?`, `Push ${commits} ke ${target}?`)
})
function confirm() {
  git.isAskingPush = false
  void push()
}
</script>

<template>
  <ToolCards v-model="selected" :cards="cards" />
  <AskDialog v-if="git.isAskingPush && git.copy" :icon="ArrowUp" :title="question" action="Push" @cancel="git.isAskingPush = false" @confirm="confirm">
    {{ git.copy.branch === git.copy.mainBranch
      ? tr('This is the main branch. Everyone who works on the project gets these commits.', 'Ini branch utama. Semua orang di proyek ini akan menerima commit ini.')
      : tr('Others who can open the project will see these commits.', 'Orang lain yang bisa membuka proyek ini akan melihat commit ini.') }}
  </AskDialog>
</template>
