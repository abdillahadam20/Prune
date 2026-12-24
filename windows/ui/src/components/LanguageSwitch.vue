<script setup lang="ts">
import { language, tr, type Language } from '../language'
import SegmentSwitch from './SegmentSwitch.vue'

const options: [Language, string][] = [['en', 'English'], ['id', 'Indonesia']]
</script>

<template><SegmentSwitch v-model="language" :label="tr('Language', 'Bahasa')" :options="options" /></template>
