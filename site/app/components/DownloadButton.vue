<script setup lang="ts">
import type { System } from '@/data/downloads'
import { ChevronDown, History } from '@lucide/vue'
import { Button } from '@/components/ui/button'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { downloads, macFile, releasesUrl, windowsFile } from '@/data/downloads'

// The split button of the hero and of the last section, on its dark panel.
defineProps<{ onDark?: boolean }>()

const { t } = useI18n()
const localePath = useLocalePath()

const ready = downloads.filter(platform => platform.available)
const notReady = downloads.filter(platform => !platform.available)
const brew = computed(() => ({ path: localePath('/'), hash: '#homebrew' }))

// Drawn for a Mac first. The browser tells after loading what it runs on.
const system = ref<System | null>(null)
const main = computed(() => {
  if (system.value === 'linux') return null
  return system.value === 'windows' ? { system: 'windows' as const, href: windowsFile, label: 'download.forWindows' } : { system: 'mac' as const, href: macFile, label: 'download.mac' }
})

onMounted(() => {
  system.value = detectSystem()
})

function detectSystem(): System | null {
  const data = (navigator as Navigator & { userAgentData?: { platform?: string } }).userAgentData
  const name = `${data?.platform ?? ''} ${navigator.userAgent}`.toLowerCase()
  // An iPad calls itself a Mac, but no Mac has a touch screen.
  if (navigator.maxTouchPoints > 1 && /mac|ipad|iphone|ipod/.test(name)) return null
  if (/ipad|iphone|ipod|android/.test(name)) return null
  if (name.includes('mac')) return 'mac'
  if (name.includes('win')) return 'windows'
  if (name.includes('linux') || name.includes('x11')) return 'linux'
  return null
}

// The two halves share one pill, so the inner corners stay square.
const left = { borderTopRightRadius: 0, borderBottomRightRadius: 0 }
const right = { borderTopLeftRadius: 0, borderBottomLeftRadius: 0 }
// The rows' marks take the colour of their text.
const mark = 'size-[18px] text-current'
const row = 'gap-3 px-2.5 py-2 text-[15px] text-popover-foreground no-underline'
const light = 'bg-white text-deep hover:bg-accent hover:text-deep'
</script>

<template>
  <!-- 310px is the widest the two labels get, so the row does not move when they change. -->
  <div class="inline-flex min-w-[310px] max-[340px]:min-w-0">
    <Button
      as-child
      size="pill-lg"
      :variant="main ? 'default' : 'secondary'"
      :style="left"
      :class="['flex-1', onDark ? light : '', main ? '' : 'pointer-events-none']"
    >
      <a v-if="main" :href="main.href" class="no-underline">
        <SystemMark :system="main.system" class="size-5" />
        {{ t(main.label) }}
      </a>
      <span v-else>
        <SystemMark system="linux" class="size-5" />
        {{ t('download.noLinux') }}
      </span>
    </Button>

    <!-- Not modal: a modal menu hides the scrollbar and the page jumps. -->
    <DropdownMenu :modal="false">
      <DropdownMenuTrigger as-child>
        <Button
          size="pill-split"
          :style="right"
          :class="[onDark ? light : '', onDark ? 'border-l border-deep/15' : 'border-l border-primary-foreground/25']"
          :aria-label="t('download.more')"
        >
          <ChevronDown class="size-5" aria-hidden="true" />
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" class="w-[19rem] rounded-xl p-1.5">
        <template v-for="platform in ready" :key="platform.system">
          <DropdownMenuItem v-for="file in platform.files" :key="file.label" as-child>
            <a :class="row" :href="file.href"><SystemMark :system="platform.system" :class="mark" />{{ t(file.label) }}</a>
          </DropdownMenuItem>
          <DropdownMenuLabel v-if="platform.system === 'mac'" class="pt-0 pb-1.5 pr-2.5 pl-10 text-[13px] font-normal text-muted-foreground">
            {{ t('download.oneFile') }}
          </DropdownMenuLabel>
        </template>
        <DropdownMenuItem as-child>
          <NuxtLink :class="row" :to="brew"><SystemMark system="homebrew" :class="mark" />{{ t('download.homebrew') }}</NuxtLink>
        </DropdownMenuItem>
        <DropdownMenuItem as-child>
          <a :class="row" :href="releasesUrl"><History :class="mark" aria-hidden="true" />{{ t('download.versions') }}</a>
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuItem v-for="platform in notReady" :key="platform.system" disabled class="px-2.5 py-2 text-[15px] gap-3">
          <SystemMark :system="platform.system" :class="mark" />
          {{ t(platform.name) }}
          <span class="ml-auto text-xs text-muted-foreground">{{ t('download.notYet') }}</span>
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  </div>
</template>
