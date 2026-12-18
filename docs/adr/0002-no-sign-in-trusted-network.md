# No sign-in; the network is the boundary

Choreban has no sign-in and no idea who is using it: anyone who can reach the server can read and change everything. Access is controlled by the network instead. The server is only reachable on the home network, or from outside through a private network (Tailscale), and is never exposed to the public internet. We chose this over accounts or a shared Household passcode because all Members are equals and trust each other, and it removes sign-in from both the server and the app.

Tailscale is a third-party service, which sits awkwardly beside [ADR 0003](./0003-self-hosted-server.md). We accept it because Tailscale only decides which devices can reach the server. It never holds the Household's data or runs any part of Choreban, and the app keeps working on the home network without it.

## Consequences

If the server is ever exposed to the public internet, anyone can change the Household's Chores. Adding sign-in later would touch every API endpoint and the app's first-launch flow.
