// Register before Firebase so taps can pass through the app's login and role gate.
self.addEventListener('notificationclick', event => {
  const id = event.notification.data?.FCM_MSG?.data?.alertId;
  if (!id || !/^[A-Za-z0-9_-]{1,128}$/.test(id)) return;
  event.stopImmediatePropagation();
  event.notification.close();
  const url = new URL('./', self.location.href);
  url.searchParams.set('alert', id);
  event.waitUntil(self.clients.openWindow(url.href));
});

importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-messaging-compat.js');
firebase.initializeApp({
    apiKey: 'YOUR_apiKey',
    appId: 'YOUR_appId',
    messagingSenderId: 'YOUR_messagingSenderId',
    projectId: 'YOUR_projectId',
    authDomain: 'YOUR_authDomain',
    storageBucket: 'YOUR_storageBucket',
    measurementId: 'YOUR_measurementId',
  });
firebase.messaging();

