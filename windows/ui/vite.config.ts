import tailwind from '@tailwindcss/vite'
import vue from '@vitejs/plugin-vue'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [vue(), tailwind()],
  clearScreen: false,
  server: { port: 1420, strictPort: true },
  // WebView2 is always a recent Chromium.
  build: { target: 'chrome120' },
})
