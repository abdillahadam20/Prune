<template>
  <div class="grid items-start gap-10 wide:grid-cols-[minmax(0,1fr)_332px]">
    <div class="min-w-0"><slot /></div>
    <div class="min-w-0"><slot name="panel" /></div>
  </div>
</template>
