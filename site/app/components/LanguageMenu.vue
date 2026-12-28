<script setup lang="ts">
// The language as one small button in the bar. The phone menu shows both side by side.
import { Check, Globe } from '@lucide/vue'
import { Button } from '@/components/ui/button'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'

const { t, locale, locales } = useI18n()
const localePath = useLocalePath()
const switchLocalePath = useSwitchLocalePath()

const languages = computed(() => locales.value
  .map(one => ({ code: one.code, name: one.name, to: switchLocalePath(one.code) || localePath('/', one.code) }))
  .sort((a, b) => b.code.localeCompare(a.code)))
</script>

<template>
  <DropdownMenu :modal="false">
    <DropdownMenuTrigger as-child>
      <Button variant="ghost" size="pill" class="gap-1.5 px-3 text-[14.5px] text-foreground" :aria-label="`${t('lang.label')}, ${locale.toUpperCase()}`">
        <Globe class="size-[17px]" aria-hidden="true" />{{ locale.toUpperCase() }}
      </Button>
    </DropdownMenuTrigger>
    <DropdownMenuContent align="center" class="min-w-[10.5rem] rounded-xl p-1.5">
      <DropdownMenuItem v-for="one in languages" :key="one.code" as-child>
        <NuxtLink :to="one.to" :lang="one.code" :hreflang="one.code" :aria-current="one.code === locale ? 'true' : undefined" class="px-2.5 py-2 text-[15px] text-popover-foreground no-underline">
          {{ one.name }}<Check v-if="one.code === locale" class="ml-auto size-4 text-primary" aria-hidden="true" />
        </NuxtLink>
      </DropdownMenuItem>
    </DropdownMenuContent>
  </DropdownMenu>
</template>
