<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/logo-dark.png">
    <img alt="Assentry" src=".github/assets/logo-light.png" width="320">
  </picture>
</p>

# Assentry mobile app

[MIT licensed](./LICENSE). The [Assentry](https://assentry.io) app for people on their phones. Assentry lets AI agents sign in to websites for a person, with their permission and without their password.

This app is for people who use Assentry, not for developers. It does everything the people's side of [assentry.io](https://assentry.io/dashboard) does:

- **Account:** sign up, log in, confirm your email.
- **Overview:** what needs your attention.
- **Profile:** your details, each one Approved or Not approved for sharing, plus details your agents have suggested.
- **Agents:** connect your AI (one connection per AI), choose which details each agent may share, revoke an agent, and delete a revoked one.
- **Activity:**
  - **Sign-ins:** the sites you've allowed, each with the dates your agents signed in, plus anything waiting for your approval.
  - **Other activity:** everything else your agents did.

The developer side (developer console, apps, API keys) stays on the web.

## Reaching you when an agent is stuck

Sometimes an agent can't go on until you act: allowing a new site, approving a sign-in, or adding a detail a site asked for. The app makes sure you hear about it.

- **Assentry decides when to reach you, not the agent.** When an agent needs you, Assentry opens a request and follows the rules you set. An agent can't ring you on its own.
- **It steps up until you answer:**
  1. The request shows in the app.
  2. A notification.
  3. An urgent notification.
  4. If you've turned it on and it's still waiting, your phone rings, like a call but never a real one, and a full-screen request says what the agent needs, with the answers right there.
  5. If you've turned it on, an email.
- **You're in control:**
  - how long before each step;
  - quiet hours;
  - which agents may ring you;
  - muting any agent.
- **How often it rings:** a minute after something starts waiting, then every 1, 2, 3 or 5 minutes (your choice, every 3 by default) until 10 minutes have passed or you answer. Every ring shows in Activity.
- **No number to share.** The app reaches you through your Assentry account, so nobody can ring you just by knowing an address, and sites can't use it to link you between them.

## Design

How the app looks and behaves, down to sizes, colours, fonts and motion, is in [docs/UX.md](docs/UX.md). Build to it.

## Running it

The app is built with Flutter. It talks to the live Assentry service unless told otherwise.

```sh
flutter pub get
flutter run                                  # the live service
flutter run --dart-define=LOCAL=true         # the Assentry service running on this computer
flutter test                                 # tests, including the house rules
```

With `LOCAL=true`, a phone on the same Wi-Fi reaches this computer by its local name (set `--dart-define=DEV_HOST=...` if yours differs). The first time, allow Local Network for Assentry when the phone asks.

To see the request screen without waiting for a real agent, run `npx tsx scripts/reachDemo.ts you@example.com` in the assentry repository against a local database. It creates a real waiting item; the service then notifies, and rings if your rules allow. Nothing in the app, and no endpoint, can ring a phone on demand.

Notifications and rings reaching a closed app need push keys on the service: an Apple push key for iPhones, and a Firebase project for Android phones. Without them, the app still shows what is waiting while it is open.

## Related

- [assentry/assentry](https://github.com/assentry/assentry): the Assentry service and website.
- [assentry/assentry-sdk](https://github.com/assentry/assentry-sdk): the SDK websites use to accept Assentry sign-ins.

## Contact

info@assentry.io
