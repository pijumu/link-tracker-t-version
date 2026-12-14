const $ = id => document.getElementById(id);
function status(text, error = false) { $('status').textContent = text; $('status').classList.toggle('error', error); }
async function api(path, method = 'GET', body) {
  const response = await fetch('/api' + path, { method, headers: method === 'GET' ? {} : { 'Content-Type': 'application/json' }, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await response.text();
  let data; try { data = text ? JSON.parse(text) : null; } catch { data = null; }
  if (!response.ok) throw new Error(data?.message || `Запрос не выполнен (${response.status}). Проверьте сервисы.`);
  return data;
}
const tags = value => value.split(',').map(s => s.trim()).filter(Boolean);
function button(text, className, action) { const el = document.createElement('button'); el.type = 'button'; el.textContent = text; el.className = className; el.addEventListener('click', () => run(action, el)); return el; }
async function run(action, source) { if (source) source.disabled = true; try { await action(); } catch (e) { status(e.message, true); } finally { if (source) source.disabled = false; } }
async function loadLinks() {
  const filter = $('filter').value.trim();
  const data = await api('/links' + (filter ? '?tags=' + encodeURIComponent(filter) : ''));
  $('count').textContent = data.size;
  $('links').replaceChildren();
  if (!data.size) { const empty = document.createElement('p'); empty.className = 'empty'; empty.textContent = filter ? 'Ссылок с таким тегом нет.' : 'Пока нет ссылок. Добавьте первую выше.'; $('links').append(empty); }
  for (const link of data.links) {
    const row = document.createElement('article'); row.className = 'link';
    const anchor = document.createElement('a'); anchor.textContent = link.url; anchor.href = link.url; anchor.target = '_blank'; anchor.rel = 'noopener noreferrer'; row.append(anchor);
    const actions = document.createElement('div'); actions.className = 'actions';
    actions.append(button('Тест события', 'secondary', async () => { const result = await api('/events/' + link.id, 'POST', {}); status(`Kafka приняла событие: раздел ${result.partition}, смещение ${result.offset}. Ожидаем обработку…`); await loadEvents(); }));
    actions.append(button('Удалить', 'danger', async () => { await api('/links', 'DELETE', {url: link.url}); await loadLinks(); status('Ссылка удалена.'); }));
    row.append(actions);
    const form = document.createElement('form'); form.className = 'tag-form';
    const label = document.createElement('label'); label.textContent = 'Теги';
    const input = document.createElement('input'); input.value = link.tags.join(', '); input.maxLength = 152; label.append(input);
    const save = document.createElement('button'); save.textContent = 'Сохранить теги'; save.className = 'secondary';
    form.append(label, save); form.addEventListener('submit', event => { event.preventDefault(); run(async () => { await api('/links/' + link.id + '/tags', 'PUT', {tags: tags(input.value)}); await loadLinks(); status('Теги сохранены.'); }, save); });
    row.append(form); $('links').append(row);
  }
  const cache = await api('/cache'); $('cache').textContent = cache.present ? `Список сохранён в Redis · TTL ${cache.ttlSeconds} с` : 'Список получен без кэша';
}
async function loadEvents() {
  const events = await api('/notifications'); $('events').replaceChildren();
  for (const event of events) { const li = document.createElement('li'); li.textContent = event; $('events').append(li); }
  if (!events.length) { const li = document.createElement('li'); li.textContent = 'Обновлений пока нет.'; $('events').append(li); }
}
$('add-form').addEventListener('submit', event => { event.preventDefault(); run(async () => { await api('/links', 'POST', {url: $('url').value.trim(), tags: tags($('tags').value), filters: []}); $('add-form').reset(); await loadLinks(); status('Ссылка добавлена.'); }, event.submitter); });
$('filter-form').addEventListener('submit', event => { event.preventDefault(); run(loadLinks, event.submitter); });
$('refresh').addEventListener('click', event => run(async () => { await loadLinks(); status('Список обновлён.'); }, event.currentTarget));
$('refresh-events').addEventListener('click', event => run(loadEvents, event.currentTarget));
run(async () => { await api('/workspace', 'POST', {}); await loadLinks(); await loadEvents(); status('Готово. Добавляйте ссылки и проверяйте обновления.'); });
setInterval(() => { if (!document.hidden) run(loadEvents); }, 5000);
