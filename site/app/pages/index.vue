<script setup lang="ts">
const { t } = useI18n()
const localePath = useLocalePath()

const icon = useAsset('/img/prune-icon.svg')
const guide = computed(() => localePath('/guide'))
const guideInstall = computed(() => `${localePath('/guide')}#install`)

usePageSeo({
  title: t('meta.title'),
  description: t('meta.description'),
})
</script>

<template>
  <div>
    <section class="hero center">
      <div class="wrap">
        <img class="appicon" :src="icon" alt="" width="108" height="108">
        <h1>{{ t('hero.line1') }}<br>{{ t('hero.line2') }}</h1>
        <p class="sub">{{ t('hero.sub') }}</p>
        <div class="actions">
          <NuxtLink class="pill large" :to="{ path: localePath('/'), hash: '#download' }">{{ t('hero.download') }}</NuxtLink>
          <NuxtLink class="pill large quiet" :to="guide">{{ t('hero.guide') }}</NuxtLink>
        </div>
        <p class="small">{{ t('hero.small') }}</p>
      </div>

      <HeroDemo />
      <p class="small">{{ t('demo.hint') }}</p>
    </section>

    <div id="screens" class="inset"><ScreenTabs /></div>

    <section id="safety" class="wrap promises">
      <h2 class="big center">{{ t('promises.title') }}</h2>
      <article class="promise">
        <div>
          <h3>{{ t('promises.asks.title') }}</h3>
          <p>{{ t('promises.asks.text') }}</p>
        </div>
        <div class="piece">
          <div class="dialog">
            <img :src="icon" alt="">
            <b>{{ t('promises.asks.dialogTitle') }}</b>
            <p>{{ t('promises.asks.dialogWhat') }}</p>
            <p>{{ t('promises.asks.dialogWarn') }}</p>
            <div><span>{{ t('promises.asks.cancel') }}</span><span>{{ t('promises.asks.confirm') }}</span></div>
          </div>
        </div>
      </article>
      <article class="promise">
        <div>
          <h3>{{ t('promises.keeps.title') }}</h3>
          <p>{{ t('promises.keeps.text') }}</p>
        </div>
        <div class="piece">
          <div class="stack">
            <div class="node amber">
              <i><AppIcon name="lock" /></i>
              <span><b>{{ t('promises.keeps.coupon.label') }}</b><small>{{ t('promises.keeps.coupon.note') }}</small></span>
            </div>
            <div class="node blue">
              <i><AppIcon name="branch" /></i>
              <span><b>{{ t('promises.keeps.checkout.label') }}</b><small>{{ t('promises.keeps.checkout.note') }}</small></span>
            </div>
            <div class="node blue">
              <i><AppIcon name="branch" /></i>
              <span><b>{{ t('promises.keeps.dark.label') }}</b><small>{{ t('promises.keeps.dark.note') }}</small></span>
            </div>
          </div>
        </div>
      </article>
      <article class="promise">
        <div>
          <h3>{{ t('promises.local.title') }}</h3>
          <p>{{ t('promises.local.text') }}</p>
        </div>
        <div class="piece">
          <div class="offline">
            <svg viewBox="0 0 190 130" fill="none" stroke="#17181c" stroke-width="7" stroke-linejoin="round" aria-hidden="true"><rect x="27" y="8" width="136" height="90" rx="11" fill="#fff" /><path d="M8 116h174" stroke-linecap="round" /><path d="M95 82V38M95 66c0-13 16-10 16-24M79 48c0 14 16 10 16 26" stroke-width="5" /><circle cx="95" cy="33" r="6" fill="#2e8b57" stroke="none" /><circle cx="111" cy="41" r="6" fill="#17181c" stroke="none" /></svg>
            <b>{{ t('promises.local.picture') }}</b>
          </div>
        </div>
      </article>
    </section>

    <section id="download" class="wrap install">
      <h2 class="big center">{{ t('install.title') }}</h2>
      <div class="ways">
        <article>
          <h3>{{ t('install.app.title') }}</h3>
          <ol>
            <li>{{ t('install.app.step1Before') }}<b>{{ t('install.app.step1File') }}</b>{{ t('install.app.step1After') }}</li>
            <li>{{ t('install.app.step2') }}</li>
            <li>{{ t('install.app.step3') }}</li>
          </ol>
          <a class="pill large" href="https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg">{{ t('install.app.download') }}</a>
        </article>
        <article>
          <h3>{{ t('install.brew.title') }}</h3>
          <p>{{ t('install.brew.textBefore') }}<code>{{ t('install.brew.code') }}</code>{{ t('install.brew.textAfter') }}</p>
          <BrewCode />
        </article>
      </div>
      <p class="small center">{{ t('install.small.before') }}<NuxtLink :to="guideInstall">{{ t('install.small.link') }}</NuxtLink>{{ t('install.small.after') }}</p>
    </section>

    <section id="questions" class="faq">
      <h2 class="big">{{ t('faq.title') }}</h2>
      <details open>
        <summary>{{ t('faq.notDeveloper.question') }}</summary>
        <p>{{ t('faq.notDeveloper.answer') }}</p>
      </details>
      <details>
        <summary>{{ t('faq.finished.question') }}</summary>
        <p>{{ t('faq.finished.answer') }}</p>
      </details>
      <details>
        <summary>{{ t('faq.undo.question') }}</summary>
        <p>{{ t('faq.undo.answer') }}</p>
      </details>
      <details>
        <summary>{{ t('faq.warning.question') }}</summary>
        <p>{{ t('faq.warning.answerBefore') }}<NuxtLink :to="guideInstall">{{ t('faq.warning.link') }}</NuxtLink>{{ t('faq.warning.answerAfter') }}</p>
      </details>
      <details>
        <summary>{{ t('faq.finishedYet.question') }}</summary>
        <p>{{ t('faq.finishedYet.answer') }}</p>
      </details>
    </section>

    <div class="inset">
      <section class="get">
        <img class="appicon" :src="icon" alt="" width="108" height="108">
        <h2 class="big">{{ t('get.title') }}</h2>
        <p class="sub">{{ t('get.sub') }}</p>
        <div class="actions">
          <NuxtLink class="pill large" :to="{ path: localePath('/'), hash: '#download' }">{{ t('get.download') }}</NuxtLink>
          <a class="pill large quiet" href="https://github.com/abdillahadam20/Prune">{{ t('get.source') }}</a>
        </div>
        <p class="small">{{ t('get.small') }}</p>
      </section>
    </div>
  </div>
</template>
