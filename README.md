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
  4. If you've turned it on and it's still waiting, your phone rings. The call screen says what the agent needs, with Approve and Decline right there.
  5. If you've turned it on, an email.
- **You're in control:**
  - how long before each step;
  - quiet hours;
  - which agents may ring you;
  - muting any agent.
- **Limits:** each agent can ring you only a few times a day, and every ring shows in Activity.
- **No number to share.** The app reaches you through your Assentry account, so nobody can ring you just by knowing an address, and sites can't use it to link you between them.

## Design

How the app looks and behaves, down to sizes, colours, fonts and motion, is in [docs/UX.md](docs/UX.md). Build to it.

## Status

Not started yet. This repository holds the plan for the app.

## Related

- [assentry/assentry](https://github.com/assentry/assentry): the Assentry service and website.
- [assentry/assentry-sdk](https://github.com/assentry/assentry-sdk): the SDK websites use to accept Assentry sign-ins.

## Contact

info@assentry.io
