# Console

Willy's own console app for iPhone and iPad (Swift, compiled). It shows:

- Google Cloud usage of all his projects, live (paid hours, functions, database)
- The Scorecard: Public group member count and the last-seen list
- Download-link clicks per app (as in the 9:17 am email)
- The Marker usage

It signs in with his Scorecard owner email and password. Every figure comes from
The Marker's helper on Cloudflare, which answers only the app owner
(worker/src/console.js in willyros01/marker). The app holds no secrets.

Built, tested in the iPhone and iPad simulators, and signed Ad Hoc (installs only on
the devices in devices.txt) by the workflow "Console app (Ad Hoc)" in willyros01/marker,
then published by Cuberoot at https://www.cuberoot-systems.com/console/.

Version: VERSION. Read App-Design-Guideline.txt (in willyros01/marker) before any change.
