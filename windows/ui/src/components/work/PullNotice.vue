<script setup lang="ts">
import { GitPullRequest, TriangleAlert } from 'lucide-vue-next'
import { computed } from 'vue'
import type { SignIn } from '../../api'
import { tr } from '../../language'
import { declinePulls, pulls, setPulls } from '../../pulls'
import { state } from '../../state'
import SignInGuide from '../git/SignInGuide.vue'

/** The first-time offer for the GitHub check, and what went wrong the last time it asked. */
const gitHub: SignIn = { service: 'gitHub', need: 'account', host: 'github.com', usesSsh: false }
const isOffered = computed(() => !pulls.isOn && !pulls.wasOffered && !!state.work?.hasGithub)
const problem = computed(() => (pulls.isOn && !pulls.isLoading ? pulls.problem : null))
const isFailed = computed(() => pulls.isOn && !pulls.isLoading && pulls.failed)
const names = computed(() => (problem.value?.kind === 'unreadable' ? problem.value.names.join(', ') : ''))
const button = 'h-8 rounded-lg px-3 text-[13px] font-semibold'
</script>

<template>
  <section v-if="isOffered || problem || isFailed" class="mb-8 flex gap-3 rounded-[10px] bg-rail p-3.5 text-[13px]">
    <component :is="isOffered ? GitPullRequest : TriangleAlert" :size="16" class="mt-0.5 shrink-0" :class="isOffered ? 'text-accent' : 'text-amber'" />
    <div class="min-w-0 flex-1 space-y-3">
      <template v-if="isOffered">
        <div>
          <p class="text-sm font-semibold">{{ tr('See where your pull requests stand?', 'Lihat status pull request kamu?') }}</p>
          <p class="mt-0.5 text-dim">{{ tr('Prune asks GitHub which ones are approved, waiting or merged. This uses the internet and the gh tool you signed in to.', 'Prune bertanya ke GitHub mana yang sudah disetujui, menunggu, atau digabung. Ini memakai internet dan alat gh yang sudah kamu login.') }}</p>
        </div>
        <div class="flex gap-2">
          <button type="button" class="bg-accent/12 text-accent" :class="button" @click="setPulls(true)">{{ tr('Show', 'Tampilkan') }}</button>
          <button type="button" class="border border-line bg-surface" :class="button" @click="declinePulls">{{ tr('Not now', 'Nanti saja') }}</button>
        </div>
      </template>
      <template v-else>
        <p v-if="isFailed || problem?.kind === 'unreadable'">{{ names ? tr(`GitHub gave no answer for ${names}. Check your connection and that your account can open it.`, `Tidak ada jawaban dari GitHub untuk ${names}. Cek internet, dan apakah akunmu punya akses.`)
          : tr('Pull requests could not be read.', 'Pull request tidak bisa dibaca.') }}</p>
        <SignInGuide v-else :sign-in="gitHub" is-only-reading :title="problem?.kind === 'notInstalled' ? tr(`Prune needs GitHub's gh tool for this`, 'Prune perlu alat gh dari GitHub untuk ini') : undefined" />
        <button type="button" class="bg-accent/12 text-accent" :class="button" @click="setPulls(true)">{{ tr('Try again', 'Coba lagi') }}</button>
      </template>
    </div>
  </section>
</template>
