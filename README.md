# Yo Entrance

Android WebView shell for the Yo Style sites. iOS is not maintained.

## Entrances

- Show: `https://979687.xyz/`
- Life: `https://life.979687.xyz/`
- Board: `https://board.979687.xyz/`
- Blog: `https://blog.979687.xyz/`

Each site runs in its own `WebViewController` kept alive behind an
`IndexedStack`, so switching tabs preserves login session, scroll position and
in-progress input. Cookies persist across restarts (Android WebView default).

## JS Bridge

Web pages can call native capabilities via the `YoBridge` channel:

```js
YoBridge.postMessage(JSON.stringify({
  action: 'share',          // share | haptic | toast | switchTab | getInfo
  payload: { text: 'hi', url: 'https://979687.xyz/' },
  callbackId: 'cb1',        // optional
}));

// Optional: receive the result
window.YoBridgeCallback = (callbackId, { ok, result }) => {
  console.log(callbackId, ok, result);
};
```

Actions:

- `share` — native share sheet; `payload.text` and/or `payload.url`.
- `haptic` — medium haptic feedback.
- `toast` — show a SnackBar; `payload.text`.
- `switchTab` — jump to another site; `payload.name` (`Show`/`Life`/`Board`/`Blog`).
- `getInfo` — returns `{ platform, appVersion }` via the callback.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

Build Android debug APK:

```sh
flutter build apk --debug
```
