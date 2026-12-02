/* global firebase, LUME_FIREBASE_CONFIG */
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');
importScripts('/firebase-config.js');

// Notification payloads are displayed by FCM while the browser is open. The
// data payload is retained so Firebase Messaging can route notification clicks
// back to Flutter's onMessageOpenedApp/getInitialMessage lifecycle.
if (LUME_FIREBASE_CONFIG) {
  firebase.initializeApp(LUME_FIREBASE_CONFIG);
  firebase.messaging();
}
