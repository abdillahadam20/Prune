<script setup lang="ts">
import { Check, Files, Folder } from 'lucide-vue-next'
import type { FolderWork } from '../../api'
import { nameOf, progress, progresses, subtitleOf } from '../../folders'
import { gigabytes } from '../../language'
import { folderItems, openWorkPage } from '../../state'
import { folderName } from '../../wording'
import GroupHeader from '../GroupHeader.vue'
import PlanTick from './PlanTick.vue'
import WorkRow from './WorkRow.vue'

defineProps<{ title: string; remark: string; folders: FolderWork[] }>()
const icon = (folder: FolderWork) => (progress(folder) === 'finished' ? Check : folder.isLoose ? Files : Folder)
const planItem = (folder: FolderWork) => folderItems.value.find((item) => item.path === folder.path) ?? null
</script>

<template>
  <section v-if="folders.length" class="mb-8">
    <GroupHeader :title="title" :remark="remark" />
    <WorkRow v-for="folder in folders" :key="folder.path" :icon="icon(folder)" :tint="progresses[progress(folder)].tint" :title="nameOf(folder)" :subtitle="subtitleOf(folder)"
      :reason="folderName(folder.latest.path)" :size="gigabytes(folder.bytes)" :hint="folder.path" @open="openWorkPage(folder.path)">
      <template #tick><PlanTick :item="planItem(folder)" :name="nameOf(folder)" /></template>
    </WorkRow>
  </section>
</template>
