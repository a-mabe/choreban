# Developing Choreban

## Running the web app with hot reload

The web app normally talks to the server it was served from. Under `flutter run -d chrome`, the page comes from Flutter's own development server instead, which is a different address, so two development-only switches connect them.

1. Start the server, allowing API calls from the page's address:

   ```sh
   cd server
   go run ./cmd/choreban -db dev.db -dev-cors http://localhost:5050
   ```

2. Run the web app on that fixed port, pointed at the server:

   ```sh
   cd app
   flutter run -d chrome --web-port 5050 --dart-define=CHOREBAN_SERVER=http://localhost:8080
   ```

`-dev-cors` must name the page's exact origin, including the port. That's why `--web-port` fixes it; without it Flutter picks a random port.

**Never use `-dev-cors` on the home server.** Choreban has no sign-in (ADR 0002), so allowing other web pages to call the API lets them change the Household's Chores. The server logs a warning whenever it's on. You can also set it with the `CHOREBAN_DEV_CORS` environment variable, so check that it isn't set in the service's environment either.

## Running the web app as it ships

To try the web app the way Members will use it, build it and let the server serve it:

```sh
cd app && flutter build web
cd ../server && go run ./cmd/choreban -db dev.db -web ../app/build/web
```

Then open `http://localhost:8080`. No `-dev-cors` or `CHOREBAN_SERVER` is needed.
