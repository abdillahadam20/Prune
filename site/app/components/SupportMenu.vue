<script setup lang="ts">
// Ways to help, from the bar. A star costs nothing, so it stands beside the paid ones.
import { Heart, Star } from '@lucide/vue'
import { Button } from '@/components/ui/button'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { repoUrl, supportWays } from '@/data/support'

const { t, locale } = useI18n()
const ways = computed(() => [...supportWays(locale.value), { text: t('support.star'), note: 'support.starNote', href: repoUrl, icon: Star }])
</script>

<template>
  <DropdownMenu :modal="false">
    <DropdownMenuTrigger as-child>
      <Button variant="ghost" size="pill" class="gap-2 px-3 text-deep hover:text-deep"><Heart class="size-[18px]" aria-hidden="true" />{{ t('nav.support') }}</Button>
    </DropdownMenuTrigger>
    <DropdownMenuContent align="end" :side-offset="12" class="w-[330px] rounded-[20px] p-5">
      <p class="font-semibold">{{ t('support.title') }}</p>
      <p class="mt-1.5 text-[14.5px] text-muted-foreground">{{ t('support.text') }}</p>
      <div class="mt-3 grid gap-2.5">
        <DropdownMenuItem v-for="way in ways" :key="way.text" as-child>
          <a :href="way.href" class="gap-3 rounded-[13px] bg-muted px-4 py-2.5 text-[15.5px] leading-tight text-foreground no-underline">
            <component :is="way.icon" class="size-5 text-primary" aria-hidden="true" />
            <span><span class="block font-semibold">{{ way.text }}</span><span class="mt-0.5 block text-[13px] text-muted-foreground">{{ t(way.note) }}</span></span>
          </a>
        </DropdownMenuItem>
      </div>
    </DropdownMenuContent>
  </DropdownMenu>
</template>
