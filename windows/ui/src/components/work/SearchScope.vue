<script setup lang="ts">
import { tr } from '../../language'
import { setSearchesHome, state } from '../../state'

/** Switches between looking everywhere and only in the chosen folders. */
</script>

<template>
  <p class="mb-8 text-[13px] text-dim">
    {{ state.searchesHome ? tr('Git projects are looked for in your whole user folder.', 'Proyek git dicari di seluruh folder pengguna.') : tr('Work is looked for only in the folders you chose.', 'Pekerjaan hanya dicari di folder yang kamu pilih.') }}
    <button type="button" :disabled="state.scanStep !== null" class="font-semibold text-accent hover:underline disabled:opacity-45" @click="setSearchesHome(!state.searchesHome)">{{ state.searchesHome ? tr('Only check my folders', 'Cek folder saya saja') : tr('Search everywhere', 'Cari di semua tempat') }}</button>
  </p>
</template>
