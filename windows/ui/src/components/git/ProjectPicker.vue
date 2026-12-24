<script setup lang="ts">
import { Folder } from 'lucide-vue-next'
import { computed, onMounted, ref, useTemplateRef } from 'vue'
import { git, projectGroups } from '../../git'
import { tr } from '../../language'

/** The searchable list of projects that the name on the Git screen opens. */
const emit = defineEmits<{ pick: [repo: string]; close: [] }>()

const query = ref('')
const groups = computed(() => projectGroups(query.value))
const search = useTemplateRef<HTMLInputElement>('search')

onMounted(() => search.value?.focus())

/** Return takes the first project on screen. */
function take() {
  const first = groups.value[0]?.rows[0]
  if (first) emit('pick', first.repo)
}
</script>

<template>
  <div class="fixed inset-0 z-10" @click="emit('close')" />
  <div class="absolute top-full left-0 z-20 mt-1.5 w-[400px] rounded-xl border border-line bg-surface p-2 shadow-xl" @keydown.escape="emit('close')">
    <label class="sr-only" for="project-search">{{ tr('Search projects', 'Cari proyek') }}</label>
    <input id="project-search" ref="search" v-model="query" type="search" :placeholder="tr('Search projects', 'Cari proyek')"
      class="mb-1.5 h-9 w-full rounded-lg border border-line px-3 text-[13.5px] outline-none placeholder:text-faint"
      @keydown.enter.prevent="take" />
    <div class="max-h-[320px] overflow-y-auto">
      <p v-if="!groups.length" class="px-2.5 py-2 text-[13px] text-dim">{{ tr('No project matches.', 'Tidak ada proyek yang cocok.') }}</p>
      <section v-for="group in groups" :key="group.title">
        <h3 class="px-2.5 pt-1.5 pb-1 text-[11.5px] font-semibold text-dim uppercase">{{ group.title }}</h3>
        <button v-for="row in group.rows" :key="row.repo" type="button" :title="row.repo"
          :aria-current="row.repo === git.repo ? 'true' : undefined"
          class="flex w-full items-center gap-2.5 rounded-lg px-2.5 py-1.5 text-left hover:bg-rail"
          :class="{ 'bg-selected': row.repo === git.repo }" @click="emit('pick', row.repo)">
          <Folder :size="14" class="shrink-0 text-dim" />
          <span class="min-w-0 flex-1">
            <span class="block truncate text-[13.5px]">{{ row.title }}</span>
            <span class="block truncate text-[11.5px] text-dim">{{ row.subtitle }}</span>
          </span>
          <span v-if="row.note" class="shrink-0 text-[11.5px] text-dim">{{ row.note }}</span>
        </button>
      </section>
    </div>
  </div>
</template>
