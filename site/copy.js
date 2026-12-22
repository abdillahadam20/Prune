document.querySelectorAll('.copy').forEach(button => button.addEventListener('click', async () => {
  const code = button.parentElement.querySelector('code')
  try {
    await navigator.clipboard.writeText(code.textContent)
    button.textContent = 'Copied'
  } catch {
    // Copying is blocked here, so leave the text selected for the keyboard shortcut.
    getSelection().selectAllChildren(code)
    button.textContent = 'Press ⌘C'
  }
  setTimeout(() => { button.textContent = 'Copy' }, 2000)
}))
