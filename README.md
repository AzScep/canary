# Canary

The platform's permanent test app: one small web container with one setting and one secret.
It is deployed the same way as every other app, by [AzScep/deployment-script](https://github.com/AzScep/deployment-script), so shipping it proves the deploy path works without touching a real app.

## What it does

- `/` shows the setting `CANARY_GREETING` and whether the secret `CANARY_SECRET` is present.
- `/status.json` reports the same as JSON; the secret appears only as `present: true` or `false`, never by value.
- `/healthz` answers `ok` while the process serves, with or without config.

The canary starts without config on purpose, so a missing setting or secret fails the smoke check instead of looking like an outage.

## Shipping it

1. Merge to `main`.
   `.github/workflows/image.yml` tests and smokes the image, then pushes it as `sha-<commit>` and `main`.
2. Press **Deploy** on [deploy.azhar.lol](https://deploy.azhar.lol), or run `./ship canary` in deployment-script.

How it runs on the server is in `apps/canary/` in deployment-script.
Its setting and secret are only on the server, in `/etc/platform/apps/canary.env`.
The image is public and holds nothing private.

## The smoke check

`smoke/smoke.mjs` is in the image, and each deploy runs it inside the new container before visitors see it.
It fails when the setting or the secret is missing.
Its checks come from the feature map in [.claude/skills/verify/features/](.claude/skills/verify/features/README.md).

### Failing a deploy on purpose

With `failProductionSmoke` set to `true` in `smoke/switches.json`, the smoke still passes in CI but fails in production, so the server deploys the release and then undoes it.
To see an automatic rollback:

1. Merge a change that sets `"failProductionSmoke": true`, and ship it.
2. The deploy fails its smoke check, and the server puts the previous release back.
3. Merge a change that sets it back to `false`.

## Development

- `npm test` runs the server, smoke and pin tests.
- `CANARY_GREETING='Hello' CANARY_SECRET=anything npm start` serves on port 8080.
- `docker build -t canary:local . && scripts/smoke-container.sh canary:local` smokes the image the way a deploy does.
