'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = __dirname;
const PORT = Number(process.argv[2] || process.env.PORT || 8000);
const NAV = JSON.parse(fs.readFileSync(path.join(ROOT, 'pages', 'nav.json'), 'utf8'));
const LANGS = Object.keys(NAV.languages);
const ASSETS = { '/style.css': 'text/css', '/app.js': 'text/javascript' };

const escape = (text) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const slugify = (text) => text.toLowerCase().replace(/<[^>]+>/g, '').replace(/[^a-z0-9À-ɏ]+/g, '-').replace(/^-|-$/g, '');

function inline(text) {
  const codes = [];
  let out = escape(text).replace(/`([^`]+)`/g, (_, code) => `\u0000${codes.push(code) - 1}\u0000`);
  out = out.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
    .replace(/\*([^*]+)\*/g, '<em>$1</em>')
    .replace(/\[([^\]]+)\]\(([^)]+)\)/g, '<a href="$2">$1</a>');
  return out.replace(/\u0000(\d+)\u0000/g, (_, i) => `<code>${codes[i]}</code>`);
}

function example(name, lang) {
  const base = path.join(ROOT, 'examples', name);
  const labels = NAV.languages[lang];
  let html = `<pre class="code" data-lang="thrust"><code>${escape(fs.readFileSync(base + '.thrt', 'utf8').trimEnd())}</code></pre>`;
  for (const [suffix, label] of [['.out', labels.output], ['.err', labels.error]]) {
    if (fs.existsSync(base + suffix)) html += `<div class="output-label">${label}</div><pre class="output">${escape(fs.readFileSync(base + suffix, 'utf8').trimEnd())}</pre>`;
  }
  return html;
}

// A small Markdown subset: headings, paragraphs, lists, tables, fenced code and `@example name`.
function render(markdown, lang) {
  const lines = markdown.split('\n');
  const html = [];
  const headings = [];
  for (let i = 0; i < lines.length;) {
    const line = lines[i];
    if (line.startsWith('```')) {
      const kind = line.slice(3).trim() || 'text';
      const body = [];
      for (i++; i < lines.length && !lines[i].startsWith('```'); i++) body.push(lines[i]);
      html.push(`<pre class="code" data-lang="${kind}"><code>${escape(body.join('\n'))}</code></pre>`);
      i++;
    } else if (line.startsWith('@example ')) {
      html.push(example(line.slice(9).trim(), lang));
      i++;
    } else if (/^#{1,3} /.test(line)) {
      const level = line.indexOf(' ');
      const text = inline(line.slice(level + 1));
      const id = slugify(text);
      if (level > 1) headings.push({ level, text: text.replace(/<[^>]+>/g, ''), id });
      html.push(`<h${level} id="${id}">${text}</h${level}>`);
      i++;
    } else if (line.startsWith('- ')) {
      const items = [];
      for (; i < lines.length && (lines[i].startsWith('- ') || lines[i].startsWith('  ')); i++) {
        if (lines[i].startsWith('- ')) items.push(lines[i].slice(2));
        else items[items.length - 1] += ' ' + lines[i].trim();
      }
      html.push(`<ul>${items.map((item) => `<li>${inline(item)}</li>`).join('')}</ul>`);
    } else if (line.startsWith('|')) {
      const rows = [];
      for (; i < lines.length && lines[i].startsWith('|'); i++) rows.push(lines[i].split(/(?<!\\)\|/).slice(1, -1).map((cell) => cell.trim().replace(/\\\|/g, '|')));
      const [head, , ...body] = rows;
      html.push(`<table><thead><tr>${head.map((c) => `<th>${inline(c)}</th>`).join('')}</tr></thead><tbody>${body.map((r) => `<tr>${r.map((c) => `<td>${inline(c)}</td>`).join('')}</tr>`).join('')}</tbody></table>`);
    } else if (line.startsWith('> ')) {
      const quote = [];
      for (; i < lines.length && lines[i].startsWith('> '); i++) quote.push(lines[i].slice(2));
      html.push(`<div class="note">${inline(quote.join(' '))}</div>`);
    } else if (line.trim() === '') {
      i++;
    } else {
      const paragraph = [];
      for (; i < lines.length && lines[i].trim() !== '' && !/^(#{1,3} |```|- |\||> |@example )/.test(lines[i]); i++) paragraph.push(lines[i]);
      html.push(`<p>${inline(paragraph.join(' '))}</p>`);
    }
  }
  return { html: html.join('\n'), headings };
}

function page(lang, slug) {
  const file = path.join(ROOT, 'pages', lang, slug + '.md');
  if (!NAV.pages.includes(slug) || !fs.existsSync(file)) return null;
  const labels = NAV.languages[lang];
  const markdown = fs.readFileSync(file, 'utf8');
  const title = markdown.split('\n')[0].replace(/^# /, '');
  const { html, headings } = render(markdown, lang);
  const position = NAV.pages.indexOf(slug);
  const link = (target) => `${target}`;
  const nav = NAV.pages.map((other) => {
    const name = fs.readFileSync(path.join(ROOT, 'pages', lang, other + '.md'), 'utf8').split('\n')[0].replace(/^# /, '');
    const classes = [other === slug ? 'current' : '', other.includes('/') ? 'sub' : ''].join(' ').trim();
    return `<a href="${link(other)}" class="${classes}">${escape(name)}</a>`;
  }).join('');
  const toc = headings.filter((h) => h.level === 2).map((h) => `<a href="${slug}#${h.id}">${h.text}</a>`).join('');
  const switcher = LANGS.map((other) => `<a href="/${other}/${slug}" class="${other === lang ? 'current' : ''}">${other.toUpperCase()}</a>`).join('');
  const neighbour = (offset, label, css) => {
    const other = NAV.pages[position + offset];
    return other ? `<a class="${css}" href="${link(other)}">${label}</a>` : '<span></span>';
  };
  return `<!doctype html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escape(title)} · thrust</title>
<base href="/${lang}/">
<link rel="stylesheet" href="/style.css">
</head>
<body>
<header><a class="brand" href="/${lang}/index">thrust</a><span class="tagline">${labels.tagline}</span><input id="search" type="search" placeholder="${labels.search}" data-nothing="${labels.nothing}" autocomplete="off"><div id="results"></div><nav class="languages">${switcher}</nav></header>
<div class="layout">
<aside class="sidebar">${nav}</aside>
<main>${html}<div class="pager">${neighbour(-1, labels.previous, 'previous')}${neighbour(1, labels.next, 'next')}</div></main>
<aside class="toc">${toc ? `<div class="toc-title">${labels.contents}</div>${toc}` : ''}</aside>
</div>
<script>window.THRUST_LANG = ${JSON.stringify(lang)};</script>
<script src="/app.js"></script>
</body>
</html>`;
}

function searchIndex(lang) {
  return NAV.pages.flatMap((slug) => {
    const markdown = fs.readFileSync(path.join(ROOT, 'pages', lang, slug + '.md'), 'utf8');
    const title = markdown.split('\n')[0].replace(/^# /, '');
    const { headings } = render(markdown, lang);
    return [{ title, page: title, url: `/${lang}/${slug}` }, ...headings.map((h) => ({ title: h.text, page: title, url: `/${lang}/${slug}#${h.id}` }))];
  });
}

function send(response, status, type, body) {
  response.writeHead(status, { 'Content-Type': `${type}; charset=utf-8` });
  response.end(body);
}

const server = http.createServer((request, response) => {
  const url = decodeURIComponent(new URL(request.url, 'http://localhost').pathname);
  if (ASSETS[url]) return send(response, 200, ASSETS[url], fs.readFileSync(path.join(ROOT, 'assets', url)));
  // A slug can name a sub page, such as `errors/preprocessor`: relative links resolve from the <base> of the page.
  const [, lang, ...parts] = url.split('/');
  const slug = parts.join('/');
  if (!LANGS.includes(lang)) {
    const preferred = (request.headers['accept-language'] || '').toLowerCase().startsWith('fr') ? 'fr' : 'en';
    response.writeHead(302, { Location: `/${preferred}/index` });
    return response.end();
  }
  if (slug === 'search.json') return send(response, 200, 'application/json', JSON.stringify(searchIndex(lang)));
  const html = page(lang, slug || 'index');
  if (html) return send(response, 200, 'text/html', html);
  send(response, 404, 'text/html', `<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="/style.css"><main class="missing"><h1>404</h1><p><a href="/${lang}/index">thrust</a></p></main>`);
});

if (require.main === module) {
  server.listen(PORT, () => console.log(`thrust documentation: http://localhost:${PORT}`));
}

module.exports = { render, page, searchIndex, NAV };
