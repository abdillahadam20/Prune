// Marks the section being read in the contents list.
const links = [...document.querySelectorAll('.toc a')]
const sections = links.map(link => document.getElementById(link.hash.slice(1)))

function mark() {
  let current = Math.max(0, sections.findLastIndex(section => section.getBoundingClientRect().top <= 140))
  // The last sections are too short to reach the top, so at the end trust the link that was clicked.
  if (innerHeight + scrollY >= document.documentElement.scrollHeight - 2) {
    const clicked = links.findIndex(link => link.hash === location.hash)
    const visible = clicked >= 0 && sections[clicked].getBoundingClientRect().top >= 0
    current = visible ? clicked : links.length - 1
  }
  links.forEach((link, i) => i === current ? link.setAttribute('aria-current', 'location') : link.removeAttribute('aria-current'))
}
addEventListener('scroll', mark, { passive: true })
addEventListener('resize', mark)
addEventListener('hashchange', mark)
mark()
