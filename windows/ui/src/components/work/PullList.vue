<script setup lang="ts">
import { Check, ChevronRight, Clock, LoaderCircle, Pencil, TriangleAlert } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openPullRequest, type OwnPullRequest } from '../../api'
import { ago, tr } from '../../language'
import { ownReason, pulls } from '../../pulls'
import GroupHeader from '../GroupHeader.vue'
import WorkRow from './WorkRow.vue'

/** The user's own pull requests. Merged ones are only a reminder, so they stay folded. */
const showsMerged = ref(false)
const failed = ref(false)
const looks = {
  needsYou: { icon: TriangleAlert, tint: 'text-amber bg-amber/12' }, ready: { icon: Check, tint: 'text-green bg-green/12' },
  waiting: { icon: Clock, tint: 'text-blue bg-blue/12' }, draft: { icon: Pencil, tint: 'text-dim bg-dim/12' },
}
const stages = Object.keys(looks) as (keyof typeof looks)[]
const open = computed(() => stages.flatMap((stage) => (pulls.own ?? []).filter((pull) => pull.stage === stage).map((pull) => ({ pull, ...looks[stage] }))))
const merged = computed(() => (pulls.own ?? []).filter((pull) => pull.stage === 'merged'))
const place = (pull: OwnPullRequest) => `${pull.project} #${pull.number}, ${ago(pull.date)}`

async function show(pull: OwnPullRequest) {
  failed.value = await openPullRequest(pull.url).then(() => false, () => true)
}
</script>

<template>
  <section v-if="pulls.isOn && pulls.own" class="mb-8">
    <GroupHeader :title="tr('Your pull requests', 'Pull request kamu')" :remark="`${open.length} ${tr('open', 'terbuka')}`" />
    <p v-if="failed" role="alert" class="pt-3 text-[13px] text-amber">{{ tr('The page could not be opened.', 'Halamannya tidak bisa dibuka.') }}</p>
    <!-- A failed account may be hiding some, so this is only said when every one answered. -->
    <p v-if="!open.length && !pulls.problem && !pulls.failed" class="py-3 text-[14px] text-dim">{{ tr('You have no open pull requests.', 'Kamu tidak punya pull request yang terbuka.') }}</p>
    <WorkRow v-for="{ pull, icon, tint } in open" :key="pull.url" :icon="icon" :tint="tint" :title="pull.title" :subtitle="place(pull)" :reason="ownReason(pull)" :hint="tr('Open on GitHub', 'Buka di GitHub')" @open="show(pull)" />
    <template v-if="merged.length">
      <button type="button" :aria-expanded="showsMerged" class="flex w-full items-center gap-2 py-3 text-[13.5px] font-medium text-dim" @click="showsMerged = !showsMerged">
        <ChevronRight :size="14" :stroke-width="2.5" :class="{ 'rotate-90': showsMerged }" />{{ tr(`${merged.length} merged in the last 7 days`, `${merged.length} sudah digabung dalam 7 hari terakhir`) }}
      </button>
      <template v-if="showsMerged">
        <button v-for="pull in merged" :key="pull.url" type="button" :title="tr('Open on GitHub', 'Buka di GitHub')" class="flex w-full items-center gap-2 border-b border-line py-2 text-left text-[13px]" @click="show(pull)">
          <Check :size="13" :stroke-width="3" class="shrink-0 text-green" /><span class="min-w-0 flex-1 truncate">{{ pull.title }}</span><span class="shrink-0 text-[12px] text-dim">{{ place(pull) }}</span>
        </button>
      </template>
    </template>
  </section>
  <p v-else-if="pulls.isOn && pulls.isLoading" class="mb-8 flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Asking GitHub…', 'Bertanya ke GitHub…') }}</p>
</template>
