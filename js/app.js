/*
 * Интерактивен каталог на футболни отбори.
 *
 * Работен процес:
 *   1. AJAX (fetch) зарежда teams.xml и teams.xsl и ги парсва с DOMParser.
 *   2. XSLTProcessor изпълнява teams.xsl с параметри от формата
 *      (sortBy, order, champ, city, q) – сортирането и филтрирането са в XSLT.
 *   3. Резултатът (HTML фрагмент) се вмъква в #output.
 *   4. D3.js и Leaflet визуализират показаните отбори (data-* атрибутите,
 *      генерирани от XSLT) и координатите на градовете от XML.
 *
 * Браузъри без вграден XSLT (Chrome 155+ премахва XSLT) получават
 * xslt-polyfill (libxslt, компилиран до WebAssembly), зареден само при нужда.
 */
(function () {
  'use strict';

  const form = document.getElementById('controls');
  const output = document.getElementById('output');
  const metricSelect = document.getElementById('metric');
  const tooltip = document.getElementById('tooltip');
  const PARAMS = ['q', 'champ', 'city', 'sortBy', 'order'];
  const DEFAULTS = { q: '', champ: '', city: '', sortBy: 'name', order: 'ascending' };

  let xmlDoc, processor, map, markerLayer;
  const cityMarkers = new Map();

  // ---------- Зареждане ----------
  function loadScript(src) {
    return new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = src;
      s.charset = 'utf-8';
      s.onload = resolve;
      s.onerror = () => reject(new Error('Неуспешно зареждане на ' + src));
      document.head.appendChild(s);
    });
  }

  async function ensureXslt() {
    if (typeof window.XSLTProcessor === 'function') return 'вграден';
    window.xsltUsePolyfillOnlyIfNeeded = true;
    window.xsltDontAutoloadXmlDocs = true;
    await loadScript('lib/xslt-polyfill.min.js');
    if (typeof window.xsltPolyfillReady === 'function') await window.xsltPolyfillReady();
    return 'полифил (WebAssembly)';
  }

  async function fetchXml(url) {
    const res = await fetch(url, { cache: 'no-cache' });
    if (!res.ok) throw new Error(url + ': HTTP ' + res.status);
    const doc = new DOMParser().parseFromString(await res.text(), 'application/xml');
    const err = doc.getElementsByTagName('parsererror')[0];
    if (err) throw new Error(url + ' не е добре оформен XML: ' + err.textContent);
    return doc;
  }

  // ---------- Състояние (параметри на XSLT) ----------
  function readState() {
    const state = { ...DEFAULTS };
    const url = new URLSearchParams(location.search);
    PARAMS.forEach((p) => { if (url.has(p)) state[p] = url.get(p); });
    return state;
  }

  function writeForm(state) {
    PARAMS.forEach((p) => { form.elements[p].value = state[p]; });
  }

  function formState() {
    const state = {};
    PARAMS.forEach((p) => { state[p] = form.elements[p].value.trim(); });
    return state;
  }

  function saveState(state) {
    const url = new URLSearchParams();
    PARAMS.forEach((p) => { if (state[p] !== DEFAULTS[p]) url.set(p, state[p]); });
    const qs = url.toString();
    history.replaceState(null, '', location.pathname + (qs ? '?' + qs : '') + location.hash);
  }

  // ---------- XSLT трансформация ----------
  function render() {
    const state = formState();
    saveState(state);
    processor.clearParameters();
    PARAMS.forEach((p) => processor.setParameter(null, p, state[p]));
    processor.setParameter(null, 'fragment', 'yes');
    const fragment = processor.transformToFragment(xmlDoc, document);
    output.replaceChildren(fragment);
    const cards = readCards();
    drawChart(cards);
    updateMap(cards);
  }

  function readCards() {
    return Array.from(output.querySelectorAll('.card')).map((el) => ({
      code: el.dataset.code,
      name: el.dataset.name,
      city: el.dataset.city,
      points: +el.dataset.points,
      titles: +el.dataset.titles,
      capacity: +el.dataset.capacity,
    }));
  }

  // ---------- Падащи менюта от XML ----------
  function fillSelect(select, nodes) {
    nodes.forEach((n) => {
      const o = document.createElement('option');
      o.value = n.getAttribute('code');
      o.textContent = n.getElementsByTagName('name')[0].textContent;
      select.appendChild(o);
    });
  }

  // ---------- D3: хоризонтална стълбовидна диаграма ----------
  const METRICS = {
    points: { label: 'Точки', fmt: d3.format(',') },
    titles: { label: 'Титли', fmt: d3.format(',') },
    capacity: { label: 'Места', fmt: (v) => d3.format(',')(v).replace(/,/g, '\u00a0') },
  };

  function drawChart(cards) {
    const key = metricSelect.value;
    const m = METRICS[key];
    const data = cards.map((c) => ({ name: c.name, code: c.code, value: c[key] }))
      .sort((a, b) => d3.descending(a.value, b.value) || d3.ascending(a.name, b.name));

    // Таблица (достъпен алтернативен изглед)
    const tbody = document.querySelector('#chart-table tbody');
    tbody.replaceChildren(...data.map((d) => {
      const tr = document.createElement('tr');
      tr.innerHTML = '<td></td><td class="num"></td>';
      tr.children[0].textContent = d.name;
      tr.children[1].textContent = m.fmt(d.value);
      return tr;
    }));
    document.querySelector('#chart-table thead th.num').textContent = m.label;

    const host = d3.select('#chart');
    host.selectAll('*').remove();
    if (!data.length) { host.append('p').attr('class', 'empty').text('Няма данни за показване.'); return; }

    const band = 30, barH = 18, margin = { top: 4, right: 56, bottom: 22, left: 150 };
    const width = Math.max(320, host.node().clientWidth || 520);
    const height = margin.top + margin.bottom + band * data.length;
    const x = d3.scaleLinear().domain([0, d3.max(data, (d) => d.value) || 1]).nice()
      .range([margin.left, width - margin.right]);
    const y = d3.scaleBand().domain(data.map((d) => d.code)).range([margin.top, height - margin.bottom]);

    const svg = host.append('svg')
      .attr('viewBox', `0 0 ${width} ${height}`)
      .attr('width', '100%')
      .attr('role', 'img')
      .attr('aria-label', `${m.label} по отбори`);

    // Рецесивна мрежа и ос
    svg.append('g').attr('class', 'grid')
      .selectAll('line').data(x.ticks(5)).join('line')
      .attr('x1', (d) => x(d)).attr('x2', (d) => x(d))
      .attr('y1', margin.top).attr('y2', height - margin.bottom);
    svg.append('g').attr('class', 'axis')
      .attr('transform', `translate(0,${height - margin.bottom})`)
      .call(d3.axisBottom(x).ticks(5).tickSize(0).tickPadding(6).tickFormat(m.fmt))
      .call((g) => g.select('.domain').remove());

    // Етикети на редовете (имена на отбори) – връзка към картата на отбора
    svg.append('g').selectAll('a').data(data).join('a')
      .attr('href', (d) => '#team-' + d.code)
      .append('text').attr('class', 'row-label')
      .attr('x', margin.left - 8).attr('y', (d) => y(d.code) + y.bandwidth() / 2)
      .attr('dy', '0.35em').attr('text-anchor', 'end').text((d) => d.name);

    // Стълбове: 4px заобляне в края, прав ъгъл при основата
    const r = 4;
    const barPath = (d) => {
      const x0 = x(0), x1 = Math.max(x(d.value), x0), y0 = y(d.code) + (y.bandwidth() - barH) / 2;
      const rr = Math.min(r, x1 - x0);
      return `M${x0},${y0}H${x1 - rr}Q${x1},${y0} ${x1},${y0 + rr}V${y0 + barH - rr}Q${x1},${y0 + barH} ${x1 - rr},${y0 + barH}H${x0}Z`;
    };
    const rows = svg.append('g').selectAll('g').data(data).join('g').attr('class', 'bar-row');
    rows.append('path').attr('class', 'bar').attr('d', barPath);
    rows.append('text').attr('class', 'value-label')
      .attr('x', (d) => x(d.value) + 6).attr('y', (d) => y(d.code) + y.bandwidth() / 2)
      .attr('dy', '0.35em').text((d) => m.fmt(d.value));
    // Зона за посочване – по-голяма от самия стълб
    rows.append('rect').attr('class', 'hit')
      .attr('x', 0).attr('width', width).attr('y', (d) => y(d.code)).attr('height', y.bandwidth())
      .on('pointerenter pointermove', (ev, d) => showTip(ev, `<strong>${escapeHtml(d.name)}</strong><br>${m.label}: ${m.fmt(d.value)}`))
      .on('pointerleave', hideTip)
      .on('click', (ev, d) => goToTeam(d.code));
  }

  function showTip(ev, html) {
    tooltip.innerHTML = html;
    tooltip.hidden = false;
    const pad = 12, w = tooltip.offsetWidth, h = tooltip.offsetHeight;
    let left = ev.clientX + pad, top = ev.clientY + pad;
    if (left + w > innerWidth) left = ev.clientX - w - pad;
    if (top + h > innerHeight) top = ev.clientY - h - pad;
    tooltip.style.left = left + 'px';
    tooltip.style.top = top + 'px';
  }
  function hideTip() { tooltip.hidden = true; }

  function escapeHtml(s) {
    return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  }

  // ---------- Leaflet: карта на градовете ----------
  function initMap() {
    if (typeof L === 'undefined') return;
    map = L.map('map', { scrollWheelZoom: false }).setView([42.75, 25.3], 7);
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 18,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
    }).addTo(map);
    markerLayer = L.layerGroup().addTo(map);
  }

  function updateMap(cards) {
    if (!map) return;
    markerLayer.clearLayers();
    cityMarkers.clear();
    const byCity = d3.group(cards, (c) => c.city);
    const cities = xmlDoc.querySelectorAll('cities > city');
    const bounds = [];
    cities.forEach((city) => {
      const code = city.getAttribute('code');
      const teams = byCity.get(code);
      if (!teams) return;
      const name = city.querySelector('name').textContent;
      const region = city.querySelector('region').textContent;
      const ll = [+city.querySelector('lat').textContent, +city.querySelector('lng').textContent];
      bounds.push(ll);
      const marker = L.circleMarker(ll, {
        radius: 6 + 3 * teams.length, color: 'var(--surface-1)', weight: 2,
        fillColor: 'var(--series-1)', fillOpacity: 0.9, className: 'city-marker',
      });
      const links = teams.map((t) => `<li><a href="#team-${t.code}" data-team="${t.code}">${escapeHtml(t.name)}</a></li>`).join('');
      marker.bindTooltip(`${escapeHtml(name)} · ${teams.length}`, { direction: 'top' });
      marker.bindPopup(`<strong>${escapeHtml(name)}</strong><br><span class="muted">област ${escapeHtml(region)}</span><ul>${links}</ul>
        <button type="button" class="link-btn" data-filter-city="${code}">Покажи само тези отбори</button>`);
      marker.addTo(markerLayer);
      cityMarkers.set(code, marker);
    });
    if (bounds.length > 1) map.fitBounds(bounds, { padding: [30, 30], maxZoom: 10 });
    else if (bounds.length === 1) map.setView(bounds[0], 10);
  }

  // ---------- Навигация ----------
  function goToTeam(code) {
    let el = document.getElementById('team-' + code);
    if (!el) {            // отборът е скрит от филтрите – изчистваме ги
      writeForm(DEFAULTS);
      render();
      el = document.getElementById('team-' + code);
    }
    if (!el) return;
    history.replaceState(null, '', location.pathname + location.search + '#team-' + code);
    el.scrollIntoView({ behavior: 'smooth', block: 'center' });
    el.classList.remove('flash'); void el.offsetWidth; el.classList.add('flash');
  }

  document.addEventListener('click', (ev) => {
    const a = ev.target.closest('a[href^="#"]');
    const btn = ev.target.closest('[data-filter-city]');
    if (btn) {
      form.elements.city.value = btn.dataset.filterCity;
      map && map.closePopup();
      render();
      return;
    }
    if (!a) return;
    const id = a.getAttribute('href').slice(1);
    if (a.classList.contains('city-link')) {
      ev.preventDefault();
      const m = cityMarkers.get(a.dataset.city);
      document.getElementById('map-panel').scrollIntoView({ behavior: 'smooth', block: 'center' });
      if (m) { map.flyTo(m.getLatLng(), 10); m.openPopup(); }
    } else if (id.startsWith('team-')) {
      ev.preventDefault();
      goToTeam(id.slice(5));
    }
  });

  // ---------- Старт ----------
  async function init() {
    try {
      const [engine, xml, xsl] = await Promise.all([ensureXslt(), fetchXml('teams.xml'), fetchXml('teams.xsl')]);
      xmlDoc = xml;
      processor = new XSLTProcessor();
      processor.importStylesheet(xsl);

      fillSelect(form.elements.champ, xmlDoc.querySelectorAll('championships > championship'));
      fillSelect(form.elements.city, xmlDoc.querySelectorAll('cities > city'));
      writeForm(readState());

      const info = xmlDoc.querySelector('info');
      const footer = document.getElementById('footer');
      footer.textContent = 'Източници: ';
      info.querySelectorAll('source').forEach((s, i) => {
        if (i) footer.append(' · ');
        const a = document.createElement('a');
        a.href = s.getAttribute('href');
        a.textContent = s.textContent;
        footer.append(a);
      });
      footer.append(` · Актуализация: ${info.querySelector('updated').textContent} · XSLT процесор: ${engine}`);

      initMap();
      render();

      let timer;
      form.addEventListener('input', (ev) => {
        clearTimeout(timer);
        timer = setTimeout(render, ev.target.name === 'q' ? 200 : 0);
      });
      form.addEventListener('submit', (ev) => { ev.preventDefault(); render(); });
      form.addEventListener('reset', () => setTimeout(render, 0));
      metricSelect.addEventListener('change', () => drawChart(readCards()));
      window.addEventListener('resize', () => drawChart(readCards()));

      if (location.hash.startsWith('#team-')) goToTeam(location.hash.slice(6));
    } catch (err) {
      console.error(err);
      output.innerHTML = '<div class="error"><strong>Каталогът не може да бъде зареден.</strong><p></p>' +
        '<p>Отворете проекта през локален уеб сървър (напр. <code>./serve.sh</code>), а не директно като файл.</p></div>';
      output.querySelector('p').textContent = err.message;
    }
  }

  init();
})();
