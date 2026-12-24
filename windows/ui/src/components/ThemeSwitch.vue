<script setup lang="ts">
import { computed } from 'vue'
import { tr } from '../language'
import { theme, type Theme } from '../theme'
import SegmentSwitch from './SegmentSwitch.vue'

const options = computed((): [Theme, string][] => [['light', tr('Light', 'Terang')], ['dark', tr('Dark', 'Gelap')], ['system', tr('Like Windows', 'Ikut Windows')]])
</script>

<template><SegmentSwitch v-model="theme" :label="tr('Appearance', 'Tampilan')" :options="options" /></template>
