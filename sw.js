// Puyo Dojo : fonctionne hors ligne. Pages : réseau d'abord (une mise à jour se voit dès l'ouverture), cache si pas de réseau.
// Images et autres fichiers : cache d'abord, mise à jour en arrière-plan.
const CACHE = 'puyodojo-v34';
const FILES = ['./', './index.html', './planche.html', './tetris.html', './manifest.webmanifest', './icon-180.png', './icon-192.png', './icon-512.png'];
self.addEventListener('install', e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES))); self.skipWaiting(); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k))))); self.clients.claim(); });
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET') return;
  const page = e.request.mode === 'navigate' || /\.html$|\/$/.test(new URL(e.request.url).pathname);
  e.respondWith(caches.open(CACHE).then(async c => {
    const hit = await c.match(e.request, { ignoreSearch: page });
    const net = fetch(e.request, page ? { cache: 'no-cache' } : undefined).then(r => { if (r && (r.ok || r.type === 'opaque')) c.put(e.request, r.clone()); return r; });
    if (page) return net.catch(() => hit || Response.error());
    return hit || net.catch(() => hit);
  }));
});
