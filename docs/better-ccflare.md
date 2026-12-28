# Machine feature toggles

Machine-local feature flags live at `/etc/nixos/features.yaml`.
The file is not stored in this repository. A repository copy such as `config/features.yaml` is gitignored.

Missing files disable optional features by default.
This allows server bootstrapping without desktop or user-tool modules.

Example:

```yaml
features:
  claude-code: true
  omp: true
  syngo: true
```

Feature names are parsed from lines with this form:

```yaml
  feature-name: true
```

Set a feature to `false`, or remove the line, to disable it.

## Available features

- `claude-code` enables the Claude Code Home Manager module.
- `claude-desktop` installs Anthropic's Linux desktop app and enables Cowork on desktop NixOS hosts. Cowork needs hardware virtualization and a paid Claude plan. Log out and back in after enabling it to join the `kvm` group.
- `omp` enables the Open Model Platform (OMP) Home Manager module.
- `gaming` installs Lutris on desktop hosts (skipped on headless hosts).
- `syngo` installs Syngo from GitHub on Linux, initializes a device identity, registers `~/p2p` as folder `p2p`, and starts a systemd user service bound to `tailscale0`.

The default for all listed features is disabled.
Host-specific profile settings still control hardware, desktop, and secret behavior.

Apply changes with:

```bash
rebuild build
rebuild
```

### Syngo peer setup

The `syngo` input uses the public GitHub repository `github:wesbragagt/syngo`.
Fetching it does not require an SSH key or tailnet access.
Update the pinned revision with `nix flake update syngo`, then run `git add -A && rebuild`.

The service creates `~/p2p` without replacing existing files. Identity and configuration stay in `~/.local/share/syngo`.
It registers folder `p2p` only when that ID and path are not already registered. A conflicting ID or path stops setup rather than replacing configuration.
TCP port 22001 binds only to the Tailscale address, leaving port 22000 available for existing Syngo instances. No peer receives access automatically.

Follow [Pair Syngo devices](syngo-pairing.md) to exchange identities, pair both devices, grant access to `p2p`, and verify file transfers.

Hunk, Mnemosyne, and qBittorrent are no longer managed by this configuration. Existing application data is preserved.


## better-ccflare

better-ccflare runs on a separate machine, `hostinger-kvm2`, not in this repository.
It is a docker-compose deployment at `/home/wesbragagt/dev/stack/packages/better-ccflare/docker-compose.yml`,
published over Tailscale as:

```text
Dashboard: https://ccflare.dory-pentatonic.ts.net/
Health:    https://ccflare.dory-pentatonic.ts.net/health
API base:  https://ccflare.dory-pentatonic.ts.net/v1
```

There is no local better-ccflare instance on any NixOS host managed by this repo.

### OMP model routing

`home/omp/config/config.yml` selects GPT-6.1 Terra for `smol`.
`home/agents/writers/default.nix` selects Luna for easy tasks, Terra for moderate tasks and Sol for hard tasks through `ompModel`.
Changing `smol` does not override writer models. Claude Code uses `claudeModel` separately.

### T3 Code with OMP

OMP 18.17.0 sends `session_settled` after a turn. `pkgs/t3code/default.nix` maps it to Pi's `agent_settled` so T3 marks the turn complete. Restart T3 Code after rebuilding to load the patched server.

### Updating better-ccflare

```bash
ssh hostinger-kvm2
cd /home/wesbragagt/dev/stack/packages/better-ccflare
sudo docker compose pull better-ccflare
sudo docker compose up -d better-ccflare
```

The image tag is `latest`; this pulls and recreates only the `better-ccflare` service, not the `tailscale` sidecar.

### Managing accounts

```bash
ssh hostinger-kvm2
sudo docker exec better-ccflare better-ccflare --list
sudo docker exec better-ccflare better-ccflare --set-priority <name> <priority>
sudo docker exec better-ccflare better-ccflare --pause <name>
sudo docker exec better-ccflare better-ccflare --resume <name>
sudo docker exec better-ccflare better-ccflare --reauthenticate <name>
```

ccflare selects the highest-priority active account that supports the request.
Auto-fallback and provider model mappings are dashboard-only settings, at
`https://ccflare.dory-pentatonic.ts.net/accounts` — there is no CLI flag for them.

Account credentials live in the `ccflare-data` docker volume on `hostinger-kvm2`.
Do not add provider tokens or OAuth data to this repository.

## Shared ccflare pointer

Claude Code and OMP both route through the same ccflare endpoint.
The single source of truth is `home/ccflare/config.yml`:

```yaml
baseUrl: https://ccflare.dory-pentatonic.ts.net
apiKey: ccflare-local
models:
  - claude-opus-4-8
  - claude-sonnet-5
  - claude-sonnet-5-5
  - claude-fable-5-1
  - claude-haiku-4-5
  - claude-sonnet-5-5
  - claude-haiku-5-5
  - gpt-5.6-luna
  - gpt-5.6-terra
  - gpt-5.6-sol
  - gpt-6-astra
  - gpt-6-luna
  - gpt-6-sol
```

Edit this file to change the base URL, API key, or model list.
The trailing `/v1` is not included in `baseUrl`.
Apply the change with `rebuild build` followed by `rebuild`.

The `home/ccflare` module reads this file at evaluation time and exposes
`config.wes.ccflare.baseUrl`, `apiKey`, and `models`.

- `home/omp/default.nix` generates `~/.omp/agent/models.yml` from these
  values, in the provider format OMP expects.

OMP also discovers model IDs from ccflare's `/v1/models` endpoint through
`discovery.type = "openai-models-list"`. Newly advertised models do not need
an entry in `home/ccflare/config.yml`. Existing entries remain available,
including Claude models that ccflare does not currently advertise.

Discovery uses a cache. Run `omp models refresh` to force a fresh fetch,
then `omp models ccflare` to inspect the available models. Discovery does
not change model roles or guarantee accurate metadata for unknown IDs;
keep the metadata overrides below for models that need them.

### Updating OMP

Update the packaged OMP release, npm lockfile, and Nix hashes with:

```bash
./scripts/update-omp.sh
```

Pass a version to update to a specific release:

```bash
./scripts/update-omp.sh 18.8.9
```

The script keeps `~/.omp/agent/config.yml` as an out-of-store symlink. The source remains `home/omp/config/config.yml`; package updates do not replace it.


### Model metadata for models OMP does not know

OMP builds model metadata from its bundled catalog. When a model ID is
missing there, OMP falls back to `contextWindow 128000`,
`maxTokens 16384`, `reasoning false` and zero cost. That breaks compaction
and cost reporting.

Add the real values to `modelMetadata` in `home/omp/default.nix`. The
generator writes them into each `models.yml` entry. `gpt-6-astra` has such
an entry.

Get the values from the models.dev catalogue, the same source OMP builds
from:

```bash
curl -s https://models.dev/api.json | jq '.openai.models["gpt-6-astra"]'
```

Check the result without a rebuild by pointing OMP at a copy:

```bash
PI_CODING_AGENT_DIR=/tmp/omp-test/agent omp models ccflare --json
```

A model requiring a newer Claude Code client version than OMP sends will fail
with `claude_code_version_too_old`. OMP hardcodes the client-version string it
impersonates for OAuth Anthropic requests; ccflare only reflects whatever
version the calling client sends. Fix by upgrading `wes.omp.version` in
`home/omp/default.nix`, not by touching ccflare.

Check the configured OMP models:

```bash
omp models ccflare --json
```

Test the default OMP route:

```bash
omp --print --no-session "Reply with exactly: ccflare verified"
```

The OMP `usage` status segment does not report ccflare usage.
It reports local OMP provider credentials.
Do not enable it when ccflare is the active route.

### Codex (GPT) model access and force_account_model

The `gpt-5.6-*` and `gpt-6-astra` models route through the Codex OAuth
accounts (`codex-work`, `codex-personal`), not the Anthropic accounts.
Keep at least one `codex` mode account active, or every GPT request fails.

By default, ccflare's `session` load-balancing strategy picks an account by
session affinity and priority, not by which account can actually serve the
requested model. A direct model request such as `gpt-5.6-luna` can land on
the pinned Anthropic account first, which returns
`{"type":"not_found_error","message":"model: gpt-5.6-luna"}` and does not
fail over, because a 404 model error is not a retryable failure class.

ccflare's dashboard-only `force_account_model` setting fixes this: with it
on, account selection only considers accounts whose own model listing (or
provider namespace) actually supports the literal requested model name. This
setting is enabled on this instance (`POST /api/config/force-account-model`,
`{"enabled": true}`).

Trade-off: this also disables the default Claude-family-to-Codex silent
fallback. Before this was enabled, a `claude-sonnet-5` request could quietly
get served by `gpt-5.6-sol` if the Anthropic account was unavailable. With
`force_account_model` on, that request now fails outright instead of
silently switching model/vendor. This is intentional: Claude requests must
not silently route to Codex.

`gpt-5.4` (not `-mini`) is not usable on this ChatGPT plan and returns
`"The 'gpt-5.4' model is not supported when using Codex with a ChatGPT
account."` This is an OpenAI account entitlement limit, not a ccflare or
repo config issue.

`gpt-5.4-mini` is not in the `codex-work` model listing, so no active
account serves it. It is removed from `home/ccflare/config.yml`.

### Do not serve GPT models from an openai-compatible account

An `openai-compatible` (console mode) account points at
`https://api.openai.com/v1` and translates the Anthropic request to OpenAI
chat completions. That adapter keeps `max_tokens`, which the GPT-5 family
rejects:

```text
400 Unsupported parameter: 'max_tokens' is not supported with this model.
Use 'max_completion_tokens' instead.
```

ccflare 3.5.79 still has this behaviour, so an image upgrade does not fix it.
The `gpt-5.6-*` names are also ccflare aliases, not real OpenAI API model
IDs. Confirm the routed account with:

```bash
ssh hostinger-kvm2 'sudo docker logs --since 5m better-ccflare 2>&1 | grep -iE "force account model|Attempting request with account"'
```

Then pause the `openai-compatible` account and resume a `codex` mode
account.

