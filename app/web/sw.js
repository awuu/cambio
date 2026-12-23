// Powiadomienia o limitach.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('push', e => {
  let m = {}; try { m = e.data.json(); } catch (x) { }
  e.waitUntil(self.registration.showNotification(m.title || 'Cambio', { body: m.body || '', tag: m.tag, data: { url: m.url || '' }, icon: '/icon-512.png' }));
});
self.addEventListener('notificationclick', e => {
  e.notification.close();
  const u = (e.notification.data || {}).url; if (u) return e.waitUntil(self.clients.openWindow(u));
  e.waitUntil(self.clients.matchAll({ type: 'window' }).then(l => l.length ? l[0].focus() : self.clients.openWindow('/')));
});
