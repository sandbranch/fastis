// The live desktop at the top of the page: a small copy of Fästis for trying
// it out. Notes are kept in this browser's localStorage, like Fästis keeps
// them on your computer, so they are where you left them next visit.

(() => {
  const desk = document.querySelector('.desk');
  if (!desk) return;
  const stage = desk.querySelector('.stage');
  const W = 1000, H = 600, TOP = 26;
  const KEY = 'fastis-demo-1';

  // The note colours of Fästis (data/Themes.css): paper is the 100 shade, ink the 900.
  const COLOURS = {
    Blueberry: ['#8cd5ff', '#002e99'], Mint: ['#89ffdd', '#007367'], Lime: ['#d1ff82', '#206b00'],
    Banana: ['#fff394', '#ad5f00'], Orange: ['#ffc27d', '#a62100'], Strawberry: ['#ff8c82', '#7a0000'],
    Bubblegum: ['#fe9ab8', '#910e38'], Grape: ['#e4c6fa', '#452981'], Cocoa: ['#a3907c', '#3d211b'],
    Slate: ['#95a3ab', '#0e141f'], Latte: ['#efdfc4', '#804b00'],
  };
  const NAMES = Object.keys(COLOURS);

  const START = [
    { title: 'Try me', colour: 'Banana', x: 330, y: 58, w: 280, h: 250, text:
      'Click anywhere in here and write.\n\n- [ ] Tick this box\n- [ ] Drag this note by its title\n' +
      '- [ ] Close it with ✕, then bring it back from the note icon in the top bar\n\n**Ctrl+B** bold, *Ctrl+I* italic' },
    { title: 'Saturday', colour: 'Lime', x: 50, y: 62, w: 240, h: 205, text:
      '- [x] Bike to the market\n- [x] Bread, the dark one\n- [ ] Return the drill to Anna\n- [ ] Plant the tulip bulbs\n- [ ] Call Mum about Sunday' },
    { title: 'Thursday', colour: 'Bubblegum', x: 735, y: 48, w: 215, h: 135, text:
      '**Dentist 14:30**\nBring the referral letter.' },
    { title: 'Soup for four', colour: 'Orange', x: 655, y: 240, w: 255, h: 225, text:
      '1. Soften onion and garlic\n2. Add 1 kg tomatoes, ½ tsp chili\n3. Simmer *20 minutes*, then blend\n4. Salt at the end, not before\n\nFreezes well. Double it next time.' },
    { title: 'Guest Wi-Fi', colour: 'Mint', x: 85, y: 320, w: 235, h: 125, text:
      'Network: **Hallonbåten**\nPassword: vinter-kanel-42' },
  ];

  let notes, z = 1;
  try { notes = JSON.parse(localStorage.getItem(KEY)); } catch (e) { notes = null; }
  if (!Array.isArray(notes) || !notes.length) notes = fresh();
  function fresh() { return START.map((n, i) => ({ ...n, id: 'n' + i, visible: true, z: i + 1 })); }

  let saveTimer = 0;
  function save() {
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => { try { localStorage.setItem(KEY, JSON.stringify(notes)); } catch (e) { /* private mode */ } }, 250);
  }

  // ---- scaling ----
  let scale = 1;
  const fit = () => { scale = desk.clientWidth / W; desk.style.setProperty('--s', scale); };
  new ResizeObserver(fit).observe(desk);
  fit();

  // ---- top bar ----
  const clock = stage.querySelector('.clock');
  const tick = () => {
    const d = new Date();
    clock.textContent = d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) + '  ' +
      d.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' });
  };
  tick(); setInterval(tick, 15000);

  const tray = stage.querySelector('.trayicon');
  const menu = stage.querySelector('.traymenu');
  tray.addEventListener('click', (e) => { e.stopPropagation(); menu.hidden ? openMenu() : closeMenu(); });
  function openMenu() {
    tray.classList.remove('nudge');
    const items = notes.map(n => `<button type="button" data-note="${n.id}" class="${n.visible ? 'on' : ''}">${esc(n.title || 'Untitled')}</button>`).join('');
    menu.innerHTML =
      '<button type="button" data-act="show">Show all notes</button>' +
      '<button type="button" data-act="hide">Hide all notes</button>' +
      '<button type="button" data-act="new">New note</button><hr>' + items +
      '<hr><button type="button" data-act="reset" class="demo-only">Put this demo back as it was</button>';
    menu.hidden = false;
    tray.setAttribute('aria-expanded', 'true');
    menu.querySelector('button').focus({ preventScroll: true });
  }
  function closeMenu() { menu.hidden = true; tray.setAttribute('aria-expanded', 'false'); }
  menu.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    const act = b.dataset.act;
    if (act === 'show') notes.forEach(n => { n.visible = true; });
    else if (act === 'hide') notes.forEach(n => { n.visible = false; });
    else if (act === 'new') { closeMenu(); return newNote(); }
    else if (act === 'reset') { notes = fresh(); stage.querySelectorAll('.dn').forEach(el => el.remove()); notes.forEach(build); }
    else if (b.dataset.note) { const n = byId(b.dataset.note); n.visible = true; raise(n); }
    closeMenu(); sync(); save();
  });
  document.addEventListener('pointerdown', (e) => {
    if (!menu.hidden && !menu.contains(e.target) && e.target !== tray && !tray.contains(e.target)) closeMenu();
    stage.querySelectorAll('.colours:not([hidden])').forEach(p => { if (!p.parentElement.contains(e.target)) p.hidden = true; });
  });
  stage.addEventListener('keydown', (e) => { if (e.key === 'Escape') { closeMenu(); stage.querySelectorAll('.colours').forEach(p => { p.hidden = true; }); } });

  // ---- notes ----
  const byId = (id) => notes.find(n => n.id === id);
  const el = (n) => stage.querySelector(`.dn[data-id="${n.id}"]`);
  const esc = (s) => s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  const ICON = {
    close: '<svg width="14" height="14" viewBox="0 0 16 16"><path d="M4 4l8 8M12 4l-8 8" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>',
    plus: '<svg width="16" height="16" viewBox="0 0 16 16"><path d="M8 3v10M3 8h10" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>',
    palette: '<svg width="16" height="16" viewBox="0 0 16 16"><circle cx="8" cy="8" r="6.2" fill="none" stroke="currentColor" stroke-width="1.6"/><circle cx="5.6" cy="6.4" r="1.2" fill="currentColor"/><circle cx="9.2" cy="5.2" r="1.2" fill="currentColor"/><circle cx="10.8" cy="8.8" r="1.2" fill="currentColor"/></svg>',
    list: '<svg width="16" height="16" viewBox="0 0 16 16"><path d="M6 4h7M6 8h7M6 12h7" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/><circle cx="3" cy="4" r="1.1" fill="currentColor"/><circle cx="3" cy="8" r="1.1" fill="currentColor"/><circle cx="3" cy="12" r="1.1" fill="currentColor"/></svg>',
  };

  function build(n) {
    const d = document.createElement('div');
    d.className = 'dn'; d.dataset.id = n.id;
    d.innerHTML =
      `<header><span class="title"></span><button type="button" class="ib close" aria-label="Close note">${ICON.close}</button></header>` +
      '<div class="body"></div>' +
      `<footer><button type="button" class="ib add" aria-label="New note">${ICON.plus}</button>` +
      `<button type="button" class="ib check" aria-label="Add a checkbox">${ICON.list}</button><span class="gap"></span>` +
      `<button type="button" class="ib paint" aria-label="Colour">${ICON.palette}</button>` +
      '<div class="colours" hidden>' + NAMES.map(c => `<button type="button" data-c="${c}" title="${c}" aria-label="${c}" style="background:${COLOURS[c][0]}"></button>`).join('') + '</div>' +
      '<span class="grip"></span></footer>';
    stage.appendChild(d);
    wire(d, n);
    paint(n); place(n); render(n);
    return d;
  }

  function paint(n) {
    const d = el(n), [c1, c9] = COLOURS[n.colour] || COLOURS.Banana;
    d.style.setProperty('--c1', c1); d.style.setProperty('--c9', c9);
    d.querySelectorAll('.colours button').forEach(b => b.setAttribute('aria-pressed', b.dataset.c === n.colour));
  }
  function place(n) {
    const d = el(n);
    d.style.left = n.x + 'px'; d.style.top = n.y + 'px'; d.style.width = n.w + 'px'; d.style.height = n.h + 'px';
    d.style.zIndex = n.z; d.hidden = !n.visible;
    d.querySelector('.title').textContent = n.title;
    z = Math.max(z, n.z);
  }
  function sync() { notes.forEach(place); }
  function raise(n) {
    if (n.z !== z) n.z = ++z;
    stage.querySelectorAll('.dn.focused').forEach(x => x.classList.remove('focused'));
    el(n).classList.add('focused');
    el(n).style.zIndex = n.z;
  }

  // Markdown as Fästis shows it: the marks stay, faded.
  function inline(s) {
    return esc(s)
      .replace(/\*\*(.+?)\*\*/g, '<span class="mk">**</span><b>$1</b><span class="mk">**</span>')
      .replace(/(^|[^*])\*([^*\s][^*]*?)\*(?!\*)/g, '$1<span class="mk">*</span><i>$2</i><span class="mk">*</span>')
      .replace(/~~(.+?)~~/g, '<span class="mk">~~</span><s>$1</s><span class="mk">~~</span>');
  }
  function render(n) {
    const body = el(n).querySelector('.body');
    body.innerHTML = n.text.split('\n').map((line, i) => {
      const pad = (s) => s ? ` style="padding-left:${s.length * 0.6}em"` : '';
      let m;
      if ((m = line.match(/^(\s*)- \[([ xX])\] ?(.*)$/))) {
        const done = m[2] !== ' ';
        return `<div class="ln task${done ? ' done' : ''}" data-i="${i}"${pad(m[1])}><span class="mk">-</span>` +
          `<input type="checkbox" data-i="${i}"${done ? ' checked' : ''} aria-label="${esc(m[3] || 'item')}"><span class="tx">${inline(m[3])}</span></div>`;
      }
      if ((m = line.match(/^(\s*)- (.*)$/))) return `<div class="ln" data-i="${i}"${pad(m[1])}><span class="mk">- </span>${inline(m[2])}</div>`;
      if ((m = line.match(/^(#{1,3}) (.*)$/))) return `<div class="ln h" data-i="${i}"><span class="mk">${m[1]} </span>${inline(m[2])}</div>`;
      return `<div class="ln" data-i="${i}">${line ? inline(line) : '&nbsp;'}</div>`;
    }).join('');
  }

  function edit(n, lineIndex) {
    const d = el(n), body = d.querySelector('.body');
    if (body.querySelector('textarea')) return;
    const ta = document.createElement('textarea');
    ta.value = n.text; ta.spellcheck = false; ta.setAttribute('aria-label', 'Note text');
    body.innerHTML = ''; body.appendChild(ta);
    let pos = ta.value.length;
    if (lineIndex != null) pos = n.text.split('\n').slice(0, lineIndex + 1).join('\n').length;
    ta.focus({ preventScroll: true }); ta.setSelectionRange(pos, pos);
    ta.addEventListener('input', () => { n.text = ta.value; save(); });
    ta.addEventListener('blur', () => { n.text = ta.value; render(n); save(); });
    ta.addEventListener('keydown', (e) => keys(e, ta, n));
  }

  function wrapSel(ta, mark) {
    const { selectionStart: a, selectionEnd: b, value: v } = ta;
    ta.setRangeText(mark + v.slice(a, b) + mark, a, b, 'end');
    if (a === b) ta.setSelectionRange(a + mark.length, a + mark.length);
  }
  function keys(e, ta, n) {
    if ((e.ctrlKey || e.metaKey) && (e.key === 'b' || e.key === 'i')) {
      e.preventDefault(); wrapSel(ta, e.key === 'b' ? '**' : '*'); n.text = ta.value; save(); return;
    }
    if (e.key === 'Escape') { ta.blur(); return; }
    if (e.key !== 'Enter' || e.shiftKey) return;
    // Enter carries a list on; Enter on an empty item ends it.
    const v = ta.value, at = ta.selectionStart, start = v.lastIndexOf('\n', at - 1) + 1, line = v.slice(start, at);
    const m = line.match(/^(\s*)(- \[[ xX]\] |- |(\d+)\. )(.*)$/);
    if (!m) return;
    e.preventDefault();
    if (!m[4].trim()) { ta.setRangeText('', start, at, 'end'); }
    else {
      const next = m[3] ? `${+m[3] + 1}. ` : m[2].startsWith('- [') ? '- [ ] ' : '- ';
      ta.setRangeText('\n' + m[1] + next, at, ta.selectionEnd, 'end');
    }
    n.text = ta.value; save();
  }

  function wire(d, n) {
    d.addEventListener('pointerdown', () => raise(n));

    // drag by the title bar
    const header = d.querySelector('header');
    header.addEventListener('pointerdown', (e) => {
      if (e.target.closest('button') || e.target.isContentEditable) return;
      e.preventDefault();
      const sx = e.clientX, sy = e.clientY, ox = n.x, oy = n.y;
      header.setPointerCapture(e.pointerId); d.classList.add('dragging');
      const move = (ev) => {
        n.x = Math.round(Math.min(W - 60, Math.max(60 - n.w, ox + (ev.clientX - sx) / scale)));
        n.y = Math.round(Math.min(H - 40, Math.max(TOP, oy + (ev.clientY - sy) / scale)));
        d.style.left = n.x + 'px'; d.style.top = n.y + 'px';
      };
      const up = () => { header.removeEventListener('pointermove', move); d.classList.remove('dragging'); save(); };
      header.addEventListener('pointermove', move);
      header.addEventListener('pointerup', up, { once: true });
      header.addEventListener('pointercancel', up, { once: true });
    });

    // resize from the corner
    const grip = d.querySelector('.grip');
    grip.addEventListener('pointerdown', (e) => {
      e.preventDefault(); e.stopPropagation();
      const sx = e.clientX, sy = e.clientY, ow = n.w, oh = n.h;
      grip.setPointerCapture(e.pointerId);
      const move = (ev) => {
        n.w = Math.round(Math.max(170, Math.min(520, ow + (ev.clientX - sx) / scale)));
        n.h = Math.round(Math.max(120, Math.min(H - TOP, oh + (ev.clientY - sy) / scale)));
        d.style.width = n.w + 'px'; d.style.height = n.h + 'px';
      };
      grip.addEventListener('pointermove', move);
      grip.addEventListener('pointerup', () => { grip.removeEventListener('pointermove', move); save(); }, { once: true });
    });

    // rename: double-click the title
    const title = d.querySelector('.title');
    title.addEventListener('dblclick', () => {
      title.contentEditable = 'true'; title.focus();
      getSelection().selectAllChildren(title);
    });
    title.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === 'Escape') { e.preventDefault(); title.blur(); } });
    title.addEventListener('blur', () => {
      title.contentEditable = 'false';
      n.title = title.textContent.trim() || 'Untitled'; title.textContent = n.title; save();
    });

    d.querySelector('.close').addEventListener('click', () => {
      n.visible = false; d.hidden = true; save();
      if (!notes.some(x => x.visible) || !sessionStorage.getItem('fastis-demo-told')) {
        tray.classList.add('nudge');
        try { sessionStorage.setItem('fastis-demo-told', '1'); } catch (e) { /* fine */ }
      }
    });
    d.querySelector('.add').addEventListener('click', () => newNote(n));
    d.querySelector('.check').addEventListener('click', () => {
      n.text = n.text.replace(/\n*$/, '') + '\n- [ ] ';
      render(n); edit(n);
    });
    const pal = d.querySelector('.colours');
    d.querySelector('.paint').addEventListener('click', () => { pal.hidden = !pal.hidden; });
    pal.addEventListener('click', (e) => {
      const b = e.target.closest('button'); if (!b) return;
      n.colour = b.dataset.c; paint(n); pal.hidden = true; save();
    });

    // the text: tick a box, or click to write
    const body = d.querySelector('.body');
    body.addEventListener('click', (e) => {
      if (e.target.matches('input[type=checkbox]')) {
        const i = +e.target.dataset.i, lines = n.text.split('\n');
        lines[i] = lines[i].replace(/\[([ xX])\]/, (_, c) => (c === ' ' ? '[x]' : '[ ]'));
        n.text = lines.join('\n'); render(n); save();
        body.querySelector(`input[data-i="${i}"]`)?.focus({ preventScroll: true });
        return;
      }
      if (e.target.closest('textarea')) return;
      const ln = e.target.closest('.ln');
      edit(n, ln ? +ln.dataset.i : null);
    });
  }

  let made = 0;
  function newNote(from) {
    const base = from || notes.filter(n => n.visible).sort((a, b) => b.z - a.z)[0];
    const colour = NAMES[(NAMES.indexOf(base ? base.colour : 'Banana') + 3 + made++) % NAMES.length];
    const n = {
      id: 'n' + Date.now().toString(36), title: 'New note', colour, text: '', visible: true, z: ++z,
      w: 230, h: 180,
      x: Math.min(W - 250, (base ? base.x : 380) + 40), y: Math.min(H - 200, (base ? base.y : 120) + 40),
    };
    notes.push(n); build(n); raise(n); edit(n); save();
  }

  notes.forEach(build);
})();
