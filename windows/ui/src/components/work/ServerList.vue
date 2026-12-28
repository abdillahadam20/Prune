<script setup lang="ts">
import { Globe } from 'lucide-vue-next'
import { ref } from 'vue'
import { openServer, type RunningServer, type WorkItem } from '../../api'
import { ago, appMemory, counted, tr } from '../../language'
import { checkWork, state } from '../../state'
import { displayName, folderName, portText } from '../../wording'
import GroupHeader from '../GroupHeader.vue'

/** Dev servers that go on in the background, often long after the work that started them. */
defineProps<{ servers: { server: RunningServer; item: WorkItem }[] }>()
const failed = ref(false)

const title = (server: RunningServer) => `${server.kind ?? server.name}${tr(' on ', ' di ')}${portText(server)}`
const origin = ({ starter }: RunningServer) => starter === 'claude' ? tr('run by Claude', 'dijalankan Claude') : starter === 'terminal' ? tr('run from a terminal', 'dijalankan dari terminal') : ''
const about = (server: RunningServer, item: WorkItem) => [folderName(item.repo), item.worktree.isMain ? '' : displayName(item), origin(server)].filter(Boolean).join(', ')
/** It makes a port of this computer reachable from the internet. */
const isTunnel = ({ kind }: RunningServer) => kind === 'ngrok' || kind === 'cloudflared'
const open = (port: number) => openServer(port).then(() => { failed.value = false }, () => { failed.value = true })
</script>

<template>
  <section class="mb-8">
    <GroupHeader :title="tr('Running servers', 'Server yang jalan')" :remark="counted(servers.length, 'server', 'server')" can-refresh :is-refreshing="state.isScanning"
      :note="tr('Started from a project and still open on a port. To stop one, press Ctrl+C in the window where it was started, or ask Claude to stop it.', 'Dinyalakan dari sebuah proyek dan masih membuka port. Untuk menghentikannya, tekan Ctrl+C di jendela tempat menyalakannya, atau minta Claude menghentikannya.')" @refresh="checkWork" />
    <p v-if="failed" role="alert" class="pt-2 text-[13px] text-amber">{{ tr('The page could not be opened. Check again whether the server still runs.', 'Halamannya tidak bisa dibuka. Cek ulang apakah server-nya masih jalan.') }}</p>
    <div v-for="{ server, item } in servers" :key="`${server.pid} ${server.startedAt}`" :title="server.folder" class="flex items-center gap-3.5 border-b border-line py-2.5">
      <span class="grid size-8 shrink-0 place-items-center rounded-lg bg-violet/12 text-violet"><Globe :size="15" :stroke-width="2.25" /></span>
      <div class="min-w-0 flex-1">
        <p class="truncate text-[15px] font-medium">{{ title(server) }}</p><p class="truncate text-[12.5px] text-dim">{{ about(server, item) }}</p>
        <p v-if="isTunnel(server)" class="text-[12.5px] text-amber">{{ tr('Makes a port of this PC reachable from the internet', 'Membuat port di PC ini bisa dibuka dari internet') }}</p>
      </div>
      <span class="shrink-0 text-[13px] text-dim">{{ tr('started ', 'dinyalakan ') + ago(server.startedAt) }}</span>
      <span class="w-16 shrink-0 text-right text-[13px] text-dim tabular-nums">{{ appMemory(server.memory) }}</span>
      <button type="button" class="h-[30px] shrink-0 rounded-lg border border-line bg-surface px-3 text-[13px] font-medium hover:bg-rail"
        :aria-label="tr(`Open ${portText(server)} in the browser`, `Buka ${portText(server)} di browser`)" @click="open(server.ports[0]!)">{{ tr('Open', 'Buka') }}</button>
    </div>
  </section>
</template>
