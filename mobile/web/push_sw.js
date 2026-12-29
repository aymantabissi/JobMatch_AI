// Service worker for Web Push only. The browser runs it in the background,
// even when JobMatch is closed: it receives the push from our backend and
// shows the notification. Registered by push.js with the scope "push/" so
// it never conflicts with Flutter's own service worker.

// App root (the folder of this file), e.g. https://jobmatch.app/
const APP_ROOT = new URL('./', self.location).href;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  let data = {};
  try {
    data = event.data ? event.data.json() : {};
  } catch (_) {
    data = { body: event.data ? event.data.text() : '' };
  }

  event.waitUntil(
    self.registration.showNotification(data.title || 'JobMatch AI', {
      body: data.body || '',
      icon: APP_ROOT + 'icons/Icon-192.png',
      badge: APP_ROOT + 'icons/Icon-192.png',
      data: { link: data.link || '/notifications' },
    })
  );
});

// Click: open the page of the notification. The app uses hash URLs
// (/#/candidate/applications). An open JobMatch tab is reused.
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const link = event.notification.data?.link || '/notifications';

  event.waitUntil(
    (async () => {
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      const tab = windows.find((w) => w.url.startsWith(APP_ROOT));
      if (tab) {
        await tab.focus();
        tab.postMessage({ type: 'jobmatch-open', link }); // push.js changes the page
        return;
      }
      await self.clients.openWindow(APP_ROOT + '#' + link);
    })()
  );
});
