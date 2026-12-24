<script setup lang="ts">
import { Check, Copy } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import type { SignIn } from '../../api'
import { tr } from '../../language'

/** The steps in words and the commands to copy. Prune never runs these commands itself. */
const props = defineProps<{ signIn: SignIn; /** Says why the tool is needed when it is not for a push. */ title?: string; /** Reading pull requests needs only the tool itself. */ isOnlyReading?: boolean }>()
const copied = ref('')
const name = computed(() => ({ gitHub: 'GitHub', gitLab: 'GitLab', other: props.signIn.host })[props.signIn.service])

const steps = computed((): { text: string; command?: string }[] => {
  const { host, need, usesSsh } = props.signIn
  // A host that is not plain is not put into a command, and its service is unknown.
  const isPlain = /^[a-z0-9][a-z0-9.-]*$/i.test(host)
  const service = isPlain ? props.signIn.service : 'other'
  if (need === 'trustServer') {
    return [{ text: tr('Connect once and type yes, if you trust this server.', 'Hubungkan sekali lalu ketik yes, kalau kamu percaya server ini.'), command: isPlain ? `ssh -T git@${host}` : undefined }]
  }
  const install = (tool: string, id: string) => ({ text: tr(`Install the ${tool} tool, if you do not have it yet.`, `Pasang alat ${tool}, kalau belum punya.`), command: `winget install ${id}` })
  const browser = tr('Sign in. Your browser opens.', 'Login. Browser kamu akan terbuka.')
  if (service === 'gitHub') {
    const byHost = host === 'github.com' ? '' : ` --hostname ${host}`
    if (usesSsh) return [install('gh', 'GitHub.cli'), { text: tr('Sign in, and let gh add an SSH key.', 'Login, lalu biarkan gh menambahkan SSH key.'), command: `gh auth login --git-protocol ssh${byHost}` }]
    const signIn = [install('gh', 'GitHub.cli'), { text: browser, command: `gh auth login${byHost}` }]
    return props.isOnlyReading ? signIn : [...signIn, { text: tr('Let git use that sign-in.', 'Izinkan git memakai login itu.'), command: `gh auth setup-git${byHost}` }]
  }
  if (service === 'gitLab') {
    if (usesSsh) return [{ text: tr('Add your SSH key to GitLab. The guide is at docs.gitlab.com/user/ssh', 'Tambahkan SSH key kamu ke GitLab. Panduannya di docs.gitlab.com/user/ssh') }]
    return [install('glab', 'GLab.GLab'), { text: browser, command: `glab auth login --hostname ${host} --web --setup-git-credential-helper` }]
  }
  return [{ text: tr('Push once from Terminal, inside the project folder, so that git can ask for your sign-in.', 'Push sekali dari Terminal, di dalam folder proyeknya, supaya git bisa meminta login kamu.'), command: 'git push' }]
})

async function copy(command: string) {
  await navigator.clipboard.writeText(command).then(() => { copied.value = command }).catch(() => {})
}
</script>

<template>
  <div class="min-w-0 flex-1 space-y-3">
    <p class="text-sm font-semibold">{{ title ?? (signIn.need === 'trustServer' ? tr(`This PC does not know ${signIn.host} yet`, `PC ini belum mengenal ${signIn.host}`) : tr(`You are not signed in to ${name}`, `Kamu belum login ke ${name}`)) }}</p>
    <ol class="list-decimal space-y-3 pl-4 marker:text-dim">
      <li v-for="step in steps" :key="step.text">{{ step.text }}
        <span v-if="step.command" class="mt-1.5 flex items-center gap-2 rounded-[7px] border border-line bg-surface px-2.5 py-1.5">
          <code class="min-w-0 flex-1 font-mono text-xs break-all select-text">{{ step.command }}</code>
          <button type="button" :aria-label="tr('Copy command', 'Salin perintah')" :title="tr('Copy command', 'Salin perintah')" @click="copy(step.command)"><component :is="copied === step.command ? Check : Copy" :size="13" :class="copied === step.command ? 'text-green' : 'text-dim'" /></button>
        </span>
      </li>
    </ol>
    <p class="text-xs text-dim">{{ tr('You sign in with the official tool. Prune never sees your password.', 'Kamu login lewat alat resminya. Prune tidak pernah melihat password kamu.') }}</p>
  </div>
</template>
