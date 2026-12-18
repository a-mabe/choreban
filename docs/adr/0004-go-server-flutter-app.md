# A Go server and a Flutter app

The server is written in Go, and one Flutter codebase builds the iOS, Android and web apps. We chose them because the developer knows them well. Expo (React Native) was rejected because the developer doesn't like working with it. Compose Multiplatform, plain React Native and Capacitor were also considered, but each meant learning a less familiar or less mature stack, or giving up native feel.

## Consequences

The app and the server can't share code, so the API models are written by hand in both Go and Dart, and tests check that they match. Flutter web draws the page itself instead of using ordinary web page elements, so the web app loads more slowly and feels less like a website. That's acceptable because Members on iOS and Android use the native app.
