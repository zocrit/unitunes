# UniTunes

Android app for sending music to friends who use a different streaming service.

Share a song to UniTunes instead of your chat app, pick their platform, and it hands you back the share sheet with the converted link ready to send (without having to manually go through an external app or copy-pasting anything).

## Requirements

- Flutter SDK with Dart 3.11+
- Android SDK and JDK 17 or newer
- API keys if you want to convert to Spotify or Tidal

## Running

Converting to YouTube Music works without any keys. Spotify and Tidal need them:

```bash
flutter run \
  --dart-define=TIDAL_TOKEN=your_token \
  --dart-define=SPOTIFY_CLIENT_ID=your_id \
  --dart-define=SPOTIFY_CLIENT_SECRET=your_secret
```

`flutter build apk --release` takes the same flags if you want an APK.

- Tidal uses the public key baked into its own web app. Open dev tools on listen.tidal.com and look for the `x-tidal-token` header on requests to api.tidal.com. 
- Spotify credentials come from the [developer dashboard](https://developer.spotify.com/dashboard).

## Tests

`flutter test` uses saved pages. To run against the real sites:

```bash
flutter test --run-skipped --tags live
```

## How it works

Share a music link then pick UniTunes in the share sheet followed by the platform you want. It will figure out which service the link is from, scrape track/artist/album info from the page, search the target service and hand the result back to the share sheet.

## Platform support

Android only for now.

## License

MIT
