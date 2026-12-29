// Web Push helpers called from Dart (lib/core/platform/web_push_web.dart).
// All functions are safe to call: they return null / false instead of
// throwing when the browser does not support push.
(function () {
  const SCOPE = 'push/';

  const supported = () =>
    'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;

  // The VAPID public key is base64url; PushManager wants bytes
  function keyBytes(base64url) {
    const padding = '='.repeat((4 - (base64url.length % 4)) % 4);
    const raw = atob((base64url + padding).replace(/-/g, '+').replace(/_/g, '/'));
    return Uint8Array.from(raw, (c) => c.charCodeAt(0));
  }

  const registration = () => navigator.serviceWorker.getRegistration(SCOPE);

  async function current() {
    if (!supported()) return null;
    const reg = await registration();
    const sub = reg && (await reg.pushManager.getSubscription());
    return sub ? JSON.stringify(sub.toJSON()) : null;
  }

  /** Asks the permission and subscribes. JSON of the subscription, or null if refused. */
  async function subscribe(publicKey) {
    if (!supported()) return null;
    const permission = await Notification.requestPermission();
    if (permission !== 'granted') return null;

    const reg = await navigator.serviceWorker.register('push_sw.js', { scope: SCOPE });
    await navigator.serviceWorker.ready.catch(() => {});

    let sub = await reg.pushManager.getSubscription();
    // Subscribed with another server key (keys changed): start again
    if (sub && sub.options && sub.options.applicationServerKey) {
      const old = btoa(String.fromCharCode(...new Uint8Array(sub.options.applicationServerKey)))
        .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
      if (old !== publicKey.replace(/=+$/, '')) {
        await sub.unsubscribe();
        sub = null;
      }
    }
    if (!sub) {
      sub = await reg.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: keyBytes(publicKey),
      });
    }
    return JSON.stringify(sub.toJSON());
  }

  /** Stops push in this browser. Returns the old endpoint (to tell the server), or null. */
  async function unsubscribe() {
    if (!supported()) return null;
    const reg = await registration();
    const sub = reg && (await reg.pushManager.getSubscription());
    if (!sub) return null;
    const endpoint = sub.endpoint;
    await sub.unsubscribe();
    return endpoint;
  }

  // Notification clicked while a JobMatch tab was open: go to its page
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.addEventListener('message', (event) => {
      if (event.data && event.data.type === 'jobmatch-open' && event.data.link) {
        window.location.hash = event.data.link;
      }
    });
  }

  window.jobmatchPush = {
    supported,
    permission: () => (supported() ? Notification.permission : 'unsupported'),
    current,
    subscribe,
    unsubscribe,
  };
})();
