'use strict';
const KEYWORDS = new Set(('if elif else end during go define addin alloc fn const offset reset static_assert true false null as -> sizeof extern struct alias ret offsetof let peek in istype union at funcall flatout type enum flag operator strict addrof alignof array ptr').split(' '));

// Highlights the words of thrust code: they are separated by spaces, strings and comments.
function highlight(code) {
  const escape = (text) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  return code.replace(/(\/\/[^\n]*)|("(?:\\.|[^"\\])*"C?)|('(?:\\.|[^'\\])*')|(#\w+)|([^\s]+)/g, (match, comment, string, char, directive, word) => {
    if (comment) return `<span class="tok-com">${escape(comment)}</span>`;
    if (string || char) return `<span class="tok-str">${escape(match)}</span>`;
    if (directive) return `<span class="tok-kw">${escape(directive)}</span>`;
    if (KEYWORDS.has(word)) return `<span class="tok-kw">${escape(word)}</span>`;
    if (/^[+-]?(\d|0x|0b|0o)[\w.+-]*$/.test(word) || /^[+-]inf$|^nan$/.test(word)) return `<span class="tok-num">${escape(word)}</span>`;
    if (/^[^\w]+$/.test(word) || /^(dup|call\d)$/.test(word)) return `<span class="tok-op">${escape(word)}</span>`;
    return escape(word);
  });
}

document.querySelectorAll('pre.code[data-lang="thrust"] code').forEach((block) => { block.innerHTML = highlight(block.textContent); });

const input = document.getElementById('search');
const results = document.getElementById('results');
let index = null;
let active = -1;

async function search() {
  if (!index) index = await (await fetch(`/${window.THRUST_LANG}/search.json`)).json();
  const query = input.value.trim().toLowerCase();
  if (!query) { results.style.display = 'none'; return; }
  const found = index.filter((entry) => entry.title.toLowerCase().includes(query)).slice(0, 12);
  results.innerHTML = found.length
    ? found.map((entry) => `<a href="${entry.url}">${entry.title}<small>${entry.page}</small></a>`).join('')
    : `<div class="empty">${input.dataset.nothing || '—'}</div>`;
  results.style.display = 'block';
  active = -1;
}

input.addEventListener('input', search);
input.addEventListener('keydown', (event) => {
  const links = [...results.querySelectorAll('a')];
  if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
    event.preventDefault();
    active = Math.max(0, Math.min(links.length - 1, active + (event.key === 'ArrowDown' ? 1 : -1)));
    links.forEach((link, i) => link.classList.toggle('active', i === active));
  } else if (event.key === 'Enter' && links.length) {
    location.href = links[Math.max(active, 0)].href;
  } else if (event.key === 'Escape') {
    results.style.display = 'none';
  }
});
document.addEventListener('click', (event) => { if (!results.contains(event.target) && event.target !== input) results.style.display = 'none'; });
document.addEventListener('keydown', (event) => { if (event.key === '/' && document.activeElement !== input) { event.preventDefault(); input.focus(); } });
