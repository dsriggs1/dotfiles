# LLM setup: opencode + OpenRouter + Ollama

One TUI (`opencode`) for hosted and local models. Hosted models bill to one prepaid
OpenRouter balance. Config: `user/app/opencode/opencode.nix` (models, tiers, LAN
endpoints) and `system/app/ollama.nix` (local server and models).

## One-time setup

1. Create an OpenRouter account, add credits, and create an API key.
2. **Set a credit limit on the key** (OpenRouter → Keys → edit). This is the spending
   cap; it isn't managed by Nix.
3. Store the key outside git and the Nix store (paste it, then Ctrl-D):
   ```bash
   mkdir -p ~/.config/secrets && install -m600 /dev/stdin ~/.config/secrets/openrouter-api-key
   ```
   opencode reads it per request via `{file:~/.config/secrets/openrouter-api-key}`.
   `/home` is a persistent subvolume, so it survives reboots.
4. `sudo nixos-rebuild switch --flake .#nixos`. On first start `ollama-model-loader`
   pulls the local models (about 10 GB).

## Switching models

| How | What |
|---|---|
| `Tab` | Cycle primary agents (tiers): `build` (default), `fast`, `heavy`, `local`, plus `plan` |
| `/models` | Pick any model for the session: **★ Picks** first, then all of OpenRouter and Ollama |
| `opencode run -m picks/heavy "…"` | One-off run on a given model |
| `opencode run --agent local "…"` | One-off run on a tier |
| `opencode models` | List every model ID |

Favorite models in the `/models` dialog to cycle them with the favorite keybind.
Favorites live in opencode's state, not in Nix.

## Tiers and picks

Prices are $ per million tokens (input / output), from OpenRouter on 2026-12-29. For
open-weight (`:floor`) picks it's the cheapest host's price, which changes often.

| Pick | Model | Price | Fallback |
|---|---|---|---|
| `fast` (agent) | Claude Haiku 5.5 | 0.10 / 0.50 | DeepSeek V4.1 Flash 1214 |
| `default` (`build`) | Claude Sonnet 5.6 | 2 / 10 | GPT 6.2 Sol |
| `heavy` (agent) | Claude Opus 5.6 | 4 / 20 | GPT 6.3 Astra |
| `gpt` | GPT 6.2 Sol | 2 / 10 | Claude Sonnet 5.6 |
| `kimi` | Kimi K3.1 Pro (open) | 0.30 / 8.00 | GLM 5.3 |
| `qwen-coder` | Qwen3 Coder Next (open) | 0.11 / 0.80 | GLM 5.3 |
| `glm` | GLM 5.3 (open) | 0.08 / 1.55 | DeepSeek V4 Pro |
| `deepseek` | DeepSeek V4.1 Flash 1214 (open) | 0.015 / 0.06 | Qwen3.7 Flash |
| `local` (agent) | Qwen3.5 9B on Ollama | free | none |

The prices are also set on each pick (`cost` in `opencode.nix`), so the picker and
opencode's session cost display are right. Models outside the picks may show "free"
when opencode has no price data for them: that's only a label. OpenRouter still
bills them; check https://openrouter.ai/activity.

**Routing rules.**

- *Fallback:* each pick sends OpenRouter a `models: [primary, fallback]` list. If the
  primary errors, is rate-limited or is down, OpenRouter retries the next one. It
  already retries other hosts of the same model on its own.
- *Cost:* open-weight picks use `:floor`, which sends them to the cheapest host.
- *Caching:* Anthropic prompt caching (`cache_control`) is passed through. Check the
  OpenRouter activity page for cached tokens.

To change picks, edit the `picks` attrset. Check model IDs with
`curl -s https://openrouter.ai/api/v1/models | jq -r '.data[].id'`.

## Shared instructions and skills (with Claude Code)

No duplication is needed. opencode reads:

- `CLAUDE.md` in any directory without an `AGENTS.md` (project and parents), and
  `~/.claude/CLAUDE.md` globally.
- Skills from `.claude/skills/*/SKILL.md` and `~/.claude/skills/`.

Keep writing `CLAUDE.md` and `.claude/skills/`. Don't add a global
`~/.config/opencode/AGENTS.md` (`programs.opencode.context`): it disables the
`~/.claude/CLAUDE.md` fallback. A project `AGENTS.md` takes precedence over that
project's `CLAUDE.md`.

## Local and LAN models

- Local Ollama: `127.0.0.1:11434`, running on the 780M iGPU (ROCm, gfx override
  11.0.2) with a 32k context. Models are declared in `services.ollama.loadModels`; to
  show them in opencode, also list them in `localModels`. Models are kept across
  reboots in `/persist/system/var/lib/private/ollama`.
- Another machine: add an entry to `lanEndpoints` (name, `baseURL` ending in `/v1`,
  models). Any OpenAI-compatible server works: Ollama, llama.cpp, vLLM, LM Studio.
  Open the port on *that* machine; this one needs no firewall change.
- Check that the GPU is in use: `journalctl -u ollama -b | grep 'inference compute'`
  should show ROCm (or Vulkan), not only `cpu`.
