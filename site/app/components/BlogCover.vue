<script setup lang="ts">
/** The drawing of a post, by its file name. A post without one gets the plain Prune cover. */
defineProps<{ name: string }>()
</script>

<template>
  <svg viewBox="0 0 640 400" preserveAspectRatio="xMidYMid slice" aria-hidden="true" class="block size-full">
    <!-- The grey part of the storage bar, opened up. -->
    <g v-if="name === 'mac-system-data'">
      <path class="fill-violet" d="M0 0h640v400H0z" />
      <path class="fill-white/15" d="M262 152h314l44 248H60z" />
      <clipPath id="cover-bar"><rect x="64" y="76" width="512" height="76" rx="22" /></clipPath>
      <g clip-path="url(#cover-bar)">
        <path fill="#ff8a5c" d="M64 76h70v76H64z" /><path fill="#ffc94d" d="M138 76h44v76h-44z" /><path fill="#58c98a" d="M186 76h72v76h-72z" />
        <path fill="#e8e6f3" d="M262 76h314v76H262z" />
      </g>
      <g v-for="(folder, at) in [['#ffc94d', 88, 250], ['#58c98a', 214, 218], ['#ff8a5c', 340, 258], ['#8fb8ff', 466, 226]] as const" :key="at" :transform="`translate(${folder[1]} ${folder[2]})`">
        <path :fill="folder[0]" d="M0 14A12 12 0 0 1 12 2h22l12 12h42a12 12 0 0 1 12 12v44a12 12 0 0 1-12 12H12A12 12 0 0 1 0 70z" />
        <path fill="#fff" opacity=".35" d="M0 32h100v38a12 12 0 0 1-12 12H12A12 12 0 0 1 0 70z" />
      </g>
    </g>

    <!-- An app pulled out like a plant, its roots still in the ground. -->
    <g v-else-if="name === 'uninstall-mac-apps-completely'">
      <path fill="#a9c8ff" d="M0 0h640v400H0z" />
      <path class="fill-night" d="M0 212c90-14 170 6 262 2 16 26 100 26 116 0 92 4 172-16 262-2v188H0z" />
      <g transform="translate(38.4 27.2) scale(.88) rotate(-9 320 110)">
        <rect x="256" y="34" width="128" height="128" rx="32" fill="#fff" />
        <path d="M288 74h64M288 98h64M288 122h36" class="stroke-sky" stroke-width="10" stroke-linecap="round" fill="none" />
        <path d="M300 162v22M320 162v30M340 162v20" stroke="#58c98a" stroke-width="7" stroke-linecap="round" fill="none" />
      </g>
      <g fill="none" stroke="#58c98a" stroke-width="7" stroke-linecap="round">
        <path transform="translate(0 76.8) scale(1 .68)" d="M306 240c-10 44-70 34-128 62M316 244c-2 40-26 50-32 82M326 244c4 38 40 44 62 88M336 240c14 40 90 26 150 54" />
      </g>
      <g v-for="(folder, at) in [['#ffc94d', 112, 262], ['#ff8a5c', 250, 286], ['#8fb8ff', 366, 290], ['#c3b1f7', 470, 254]] as const" :key="at" :transform="`translate(${folder[1]} ${folder[2]}) scale(.68)`">
        <path :fill="folder[0]" d="M0 14A12 12 0 0 1 12 2h22l12 12h42a12 12 0 0 1 12 12v44a12 12 0 0 1-12 12H12A12 12 0 0 1 0 70z" />
      </g>
    </g>

    <!-- Memory is full, so blocks hop over to the disk. -->
    <g v-else-if="name === 'mac-swap-used'">
      <path fill="#ffc94d" d="M0 0h640v400H0z" />
      <path d="M212 168C250 40 410 40 452 190" fill="none" class="stroke-night" stroke-width="5" stroke-dasharray="2 16" stroke-linecap="round" />
      <g>
        <rect x="56" y="196" width="272" height="112" rx="16" class="fill-deep" />
        <rect v-for="x in [78, 140, 202, 264]" :key="x" :x="x" y="218" width="44" height="52" rx="8" class="fill-command" />
        <path v-for="n in 11" :key="`pin-${n}`" :d="`M${62 + n * 22} 308v18`" class="stroke-deep" stroke-width="10" />
      </g>
      <rect x="196" y="128" width="46" height="46" rx="10" class="fill-violet" transform="rotate(-12 219 151)" />
      <rect x="306" y="50" width="46" height="46" rx="10" fill="#ff8a5c" transform="rotate(10 329 73)" />
      <rect x="420" y="112" width="46" height="46" rx="10" class="fill-sky" transform="rotate(24 443 135)" />
      <rect x="392" y="196" width="192" height="130" rx="22" class="fill-night" />
      <rect x="414" y="218" width="148" height="56" rx="10" class="fill-night-soft" />
      <rect x="424" y="228" width="36" height="36" rx="8" class="fill-violet" /><rect x="468" y="228" width="36" height="36" rx="8" fill="#ff8a5c" />
      <circle cx="426" cy="300" r="7" fill="#58c98a" />
    </g>

    <!-- A project with its branches. The finished one is cut off. -->
    <g v-else-if="name === 'clean-up-git-worktrees'">
      <path class="fill-deep" d="M0 0h640v400H0z" />
      <g transform="translate(0 24)">
      <g fill="none" stroke="#fff" stroke-width="16" stroke-linecap="round">
        <path d="M320 400V84" /><path d="M320 330c0-72 128-48 128-128" /><path d="M320 236c0-60-116-40-116-108" />
        <path d="M448 144v-22" class="stroke-command" />
      </g>
      <circle cx="320" cy="72" r="22" class="fill-command" /><circle cx="204" cy="112" r="20" fill="#ffc94d" />
      <g transform="rotate(16 456 84)">
        <rect x="412" y="40" width="88" height="68" rx="14" class="fill-command" /><path d="M438 75l13 13 24-27" fill="none" class="stroke-deep" stroke-width="10" stroke-linecap="round" stroke-linejoin="round" />
      </g>
      <g fill="none" stroke="#ff8a5c" stroke-width="11" stroke-linecap="round">
        <path d="M498 154l-84 38M498 194l-84-40" /><circle cx="519" cy="145" r="19" /><circle cx="519" cy="204" r="19" />
      </g>
      <g transform="translate(92 222)">
        <path fill="#8fb8ff" d="M0 14A12 12 0 0 1 12 2h22l12 12h42a12 12 0 0 1 12 12v44a12 12 0 0 1-12 12H12A12 12 0 0 1 0 70z" /><path fill="#fff" opacity=".35" d="M0 32h100v38a12 12 0 0 1-12 12H12A12 12 0 0 1 0 70z" />
      </g>
      </g>
    </g>

    <!-- The window of Prune: two rows ticked, one kept, and the branch that was cut off. -->
    <g v-else-if="name === 'what-is-prune'">
      <path class="fill-sky" d="M0 0h640v400H0z" />
      <path d="M96 400V236M96 330c0-56-52-40-52-92" fill="none" stroke="#fff" stroke-width="16" stroke-linecap="round" />
      <circle cx="96" cy="218" r="20" class="fill-command" />
      <rect x="164" y="56" width="372" height="288" rx="26" class="fill-night" />
      <circle cx="194" cy="84" r="7" fill="#ff8a5c" /><circle cx="216" cy="84" r="7" fill="#ffc94d" /><circle cx="238" cy="84" r="7" fill="#58c98a" />
      <g v-for="(row, n) in [{ w: 172, on: true }, { w: 124, on: true }, { w: 148, on: false }]" :key="n" :transform="`translate(190 ${112 + n * 54})`">
        <rect width="320" height="44" rx="12" class="fill-night-soft" />
        <rect x="12" y="10" width="24" height="24" rx="7" :fill="row.on ? '#58c98a' : 'none'" :stroke="row.on ? '#58c98a' : '#8b8d94'" stroke-width="3" />
        <path v-if="row.on" d="M18 22l5 5 9-10" fill="none" stroke="#17181c" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" />
        <rect x="52" y="17" :width="row.w" height="10" rx="5" fill="#fff" :opacity="row.on ? 1 : .45" />
      </g>
      <rect x="370" y="284" width="140" height="40" rx="20" fill="#58c98a" /><rect x="402" y="299" width="76" height="10" rx="5" fill="#17181c" />
      <g transform="rotate(14 556 132)">
        <rect x="502" y="92" width="112" height="80" rx="18" class="fill-command" /><path d="M536 133l15 15 28-32" fill="none" class="stroke-deep" stroke-width="11" stroke-linecap="round" stroke-linejoin="round" />
      </g>
    </g>

    <g v-else>
      <path class="fill-deep" d="M0 0h640v400H0z" />
      <path d="M320 400V110M320 290c0-70 90-50 90-120M236 190c0 74 84 54 84 140" fill="none" stroke="#fff" stroke-width="20" stroke-linecap="round" />
      <circle cx="320" cy="92" r="28" class="fill-command" /><circle cx="410" cy="150" r="26" fill="#fff" />
    </g>
  </svg>
</template>
