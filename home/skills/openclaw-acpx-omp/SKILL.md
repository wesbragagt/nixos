---
name: openclaw-acpx-omp
disable-model-invocation: true
description: "Set up, verify, and fix the bridge that routes coding-related tasks from OpenClaw through acpx to the oh-my-pi (omp) coding harness on hostinger-kvm2. Use when the user asks to wire OpenClaw and acpx together, route OpenClaw coding tasks to omp/oh-my-pi, or debug this bridge."
---

# OpenClaw to acpx to oh-my-pi bridge

Goal: OpenClaw sends every coding-related task through acpx to the oh-my-pi (`omp`) coding harness, on host `hostinger-kvm2`.

## Parts

1. **oh-my-pi (`omp`)** — the coding harness. Binary at `~/.local/bin/omp` on hostinger-kvm2.
   Install: `curl -fsSL https://omp.sh/install | sh`
2. **acpx** — headless CLI client for the Agent Client Protocol (ACP). It has a built-in `pi` agent entry that runs `npx pi-acp`, the ACP server mode for oh-my-pi.
3. **OpenClaw** — the server-side agent platform. It talks to coding harnesses through its `acpx` plugin over ACP.

## Setup steps

1. Confirm `omp` is installed and on PATH.
   ```
   ssh hostinger-kvm2 'omp --version'
   ```
2. Install the acpx plugin in OpenClaw.
   ```
   ssh hostinger-kvm2 'openclaw plugins install @openclaw/acpx'
   ssh hostinger-kvm2 'openclaw config set plugins.entries.acpx.enabled true'
   ```
3. Edit the OpenClaw config file (`config.json` or equivalent) so the ACP default agent is `pi`, and `pi` is on the allow list:
   ```json5
   {
     acp: {
       enabled: true,
       backend: "acpx",
       defaultAgent: "pi",
       allowedAgents: ["pi"],
       dispatch: { enabled: true },
       stream: { deliveryMode: "live" }
     },
     plugins: {
       entries: {
         acpx: {
           enabled: true,
           config: {
             permissionMode: "approve-reads",
             nonInteractivePermissions: "fail"
           }
         }
       }
     }
   }
   ```
   `defaultAgent: "pi"` and `dispatch.enabled: true` make OpenClaw send coding tasks to oh-my-pi by default, with no manual agent choice per task.
4. Restart or reload OpenClaw so config changes take effect.

## Verify

```
ssh hostinger-kvm2 'acpx pi "list files in the current directory"'
```

This runs a one-shot ACP session against oh-my-pi through acpx. A file listing back confirms the bridge works.

Inside OpenClaw, run `/acp doctor` to confirm backend health, then `/acp spawn pi <task>` to test manual routing.

## Troubleshooting

- `acpx pi ...` fails to spawn: check `npx pi-acp` resolves, and that `omp` is on PATH for the SSH session's shell (login shells load `~/.bashrc`; non-login shells may not — check `.bashrc` has `export PATH=$HOME/.local/bin:$PATH`).
- OpenClaw does not route to `pi`: check `defaultAgent` and `allowedAgents` in the config, and that `plugins.entries.acpx.enabled` is `true`.
- Permission prompts block automated runs: adjust `plugins.entries.acpx.config.permissionMode` and `nonInteractivePermissions`.
