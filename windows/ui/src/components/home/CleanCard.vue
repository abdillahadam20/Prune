<script setup lang="ts">
import { AppWindow, CircleCheck, Ellipsis, LoaderCircle, Package } from 'lucide-vue-next'
import { computed, useTemplateRef } from 'vue'
import { gigabytes, tr } from '../../language'
import { useSize } from '../../size'
import { cleanItems, state, total } from '../../state'
import { season } from '../../season'
import BlockLabel from '../BlockLabel.vue'
import CardFireworks from '../season/CardFireworks.vue'
import SnowCap from '../season/SnowCap.vue'
import HomeCard from './HomeCard.vue'

const bar = useTemplateRef<HTMLElement>('bar')
const room = useSize(bar)

/** What can go: finished tasks, then the biggest caches, four parts at most. */
const parts = computed(() => {
  const tasks = total(cleanItems.value.filter((item) => item.work))
  const caches = cleanItems.value.filter((item) => !item.work && item.bytes > 0).map(({ isTool, name, bytes }) => ({ name, bytes, icon: isTool ? Package : AppWindow }))
  const found = [...(tasks ? [{ name: tr('Finished tasks', 'Pekerjaan selesai'), bytes: tasks, icon: CircleCheck }] : []), ...caches]
  const list = found.length <= 4 ? found : [...found.slice(0, 3), { name: tr('Others', 'Lainnya'), bytes: total(cleanItems.value) - found.slice(0, 3).reduce((sum, { bytes }) => sum + bytes, 0), icon: Ellipsis }]
  const all = list.reduce((sum, { bytes }) => sum + bytes, 0) || 1
  return list.map((part, index) => ({ ...part, width: Math.max((room.width - (list.length - 1) * 3) * part.bytes / all, 0), look: ['bg-white text-leaf', 'bg-white/70 text-leaf', 'bg-white/45 text-white', 'bg-white/30 text-white'][index] }))
})
</script>

<template>
  <HomeCard section="clean" icon-class="" class="bg-brand text-white">
    <SnowCap v-if="season === 'christmas'" /><CardFireworks v-else-if="season === 'newYear'" />
    <span v-if="!state.cleanable" class="mt-2 flex items-center gap-2.5 text-[15px] text-white/80">
      <template v-if="state.scanFailed">{{ tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') }}</template>
      <template v-else><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring sizes…', 'Menghitung ukuran…') }}</template>
    </span>
    <span v-else-if="!cleanItems.length" class="mt-1.5 text-[60px] leading-tight font-bold">{{ tr('All clean', 'Sudah bersih') }}</span>
    <template v-else>
      <span class="absolute top-4 right-[22px] flex h-9 items-center rounded-full bg-white px-[18px] text-sm font-semibold text-leaf">{{ tr('See and clean', 'Lihat dan bersihkan') }}</span>
      <span class="mt-0.5 flex items-center gap-5">
        <span class="text-[60px] leading-[76px] font-bold tracking-tight whitespace-nowrap">{{ gigabytes(total(cleanItems)) }}</span>
        <span class="max-w-[270px] text-sm text-white/85">{{ tr('safe to delete now. You see the list before anything goes.', 'aman dihapus sekarang. Kamu lihat dulu daftarnya sebelum ada yang hilang.') }}</span>
      </span>
      <span ref="bar" class="mt-2.5 flex min-h-0 flex-1 gap-[3px]">
        <span v-for="part in parts" :key="part.name" class="relative shrink-0 rounded-[10px]" :class="part.look" :style="{ width: `${part.width}px` }"><BlockLabel :name="part.name" :bytes="part.bytes" :icon="part.icon" :width="part.width" :height="room.height" /></span>
      </span>
    </template>
  </HomeCard>
</template>
