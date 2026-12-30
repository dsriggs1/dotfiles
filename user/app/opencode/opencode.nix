# opencode: one TUI for hosted (OpenRouter) and local (Ollama) models.
# Usage, tiers and one-time setup: docs/LLM-SETUP.md
#
# Instructions and skills are shared with Claude Code without extra config:
# opencode reads CLAUDE.md wherever there is no AGENTS.md, and loads skills from
# .claude/skills and ~/.claude/skills. Don't set programs.opencode.context: a
# global ~/.config/opencode/AGENTS.md disables the ~/.claude/CLAUDE.md fallback.
{lib, ...}: let
  # Read at request time; the key never enters git or the Nix store.
  openrouterKey = "{file:~/.config/secrets/openrouter-api-key}";

  # Curated OpenRouter models, shown as their own "★ Picks" provider above the
  # full OpenRouter catalogue. `fallback` is OpenRouter's `models` list: tried in
  # order when the primary errors, is rate-limited or is down. `:floor` routes
  # open-weight models to the cheapest host.
  #
  # `cost` ($ per million tokens) only feeds opencode's picker and session cost
  # display; OpenRouter bills what the serving host charges (see openrouter.ai/activity).
  # Without it, models opencode has no price data for show as "free". For `:floor`
  # picks it is the cheapest tool-capable host's price, which moves day to day.
  # Prices as of 2026-12-29. Refresh with:
  #   curl -s https://openrouter.ai/api/v1/models | jq -r '.data[] | [.id, .pricing.prompt, .pricing.completion] | @tsv'
  #   curl -s https://openrouter.ai/api/v1/models/<id>/endpoints   # per-host prices, for :floor picks
  picks = {
    fast = {
      name = "fast · Claude Haiku 5.5";
      id = "anthropic/claude-haiku-5.5";
      fallback = ["deepseek/deepseek-v4.1-flash-1214:floor"];
      cost = {
        input = 0.10;
        output = 0.50;
        cacheRead = 0.01;
        cacheWrite = 0.125;
      };
    };
    default = {
      name = "default · Claude Sonnet 5.6";
      id = "anthropic/claude-sonnet-5.6";
      fallback = ["openai/gpt-6.2-sol"];
      cost = {
        input = 2;
        output = 10;
        cacheRead = 0.10;
        cacheWrite = 2.50;
      };
    };
    heavy = {
      name = "heavy · Claude Opus 5.6";
      id = "anthropic/claude-opus-5.6";
      fallback = ["openai/gpt-6.3-astra"];
      cost = {
        input = 4;
        output = 20;
        cacheRead = 0.20;
        cacheWrite = 5;
      };
    };
    gpt = {
      name = "GPT 6.2 Sol";
      id = "openai/gpt-6.2-sol";
      fallback = ["anthropic/claude-sonnet-5.6"];
      cost = {
        input = 2;
        output = 10;
        cacheRead = 0.10;
        cacheWrite = 2.50;
      };
    };
    kimi = {
      name = "Kimi K3.1 Pro (open)";
      id = "moonshotai/kimi-k3.1-pro:floor";
      fallback = ["z-ai/glm-5.3:floor"];
      cost = {
        input = 0.30;
        output = 8;
        cacheRead = 0.15;
      };
    };
    qwen-coder = {
      name = "Qwen3 Coder Next (open)";
      id = "qwen/qwen3-coder-next:floor";
      fallback = ["z-ai/glm-5.3:floor"];
      cost = {
        input = 0.11;
        output = 0.80;
        cacheRead = 0.05;
      };
    };
    glm = {
      name = "GLM 5.3 (open)";
      id = "z-ai/glm-5.3:floor";
      fallback = ["deepseek/deepseek-v4-pro:floor"];
      cost = {
        input = 0.08;
        output = 1.55;
        cacheRead = 0.08;
      };
    };
    deepseek = {
      name = "DeepSeek V4.1 Flash 1214 (open)";
      id = "deepseek/deepseek-v4.1-flash-1214:floor";
      fallback = ["qwen/qwen3.7-flash:floor"];
      cost = {
        input = 0.015;
        output = 0.06;
        cacheRead = 0.0003;
      };
    };
  };

  # Must match services.ollama.loadModels in system/app/ollama.nix.
  localModels = {
    "qwen3.5:9b" = "Qwen3.5 9B (local)";
    "qwen3.5:4b" = "Qwen3.5 4B (local)";
  };
  # Must match OLLAMA_CONTEXT_LENGTH in system/app/ollama.nix.
  localContext = 32768;

  # Other OpenAI-compatible servers on the LAN (Ollama, llama.cpp, vLLM, LM Studio).
  # Each entry becomes its own provider in the model picker. Example:
  #   desktop = {
  #     name = "Desktop GPU";
  #     baseURL = "http://192.168.1.50:11434/v1";
  #     models = { "qwen3.6:27b" = "Qwen3.6 27B"; };
  #     context = 32768;
  #   };
  lanEndpoints = {};

  toolModel = context: name: {
    inherit name;
    capabilities.tools = true;
    limit = {
      inherit context;
      output = 8192;
    };
  };
in {
  programs.opencode = {
    enable = true;

    # Stylix sets its theme through tui.json, which OpenCode 2 ignores (and warns
    # about). Its theme file is still installed: pick "stylix" once in the TUI theme picker.
    tui = lib.mkForce {};

    settings = {
      # The `default` tier. The built-in `build` agent uses it; Tab cycles to the others.
      model = "picks/default";

      # Tier presets: primary agents with a pinned model. They keep build's tools
      # and prompt; only the model changes.
      agents = {
        fast = {
          description = "Quick edits and questions on a cheap model";
          mode = "primary";
          model = "picks/fast";
        };
        heavy = {
          description = "Planning and hard problems on the strongest model";
          mode = "primary";
          model = "picks/heavy";
        };
        local = {
          description = "Offline/private: local Ollama model, nothing leaves the machine";
          mode = "primary";
          model = "ollama/qwen3.5:9b";
        };
      };

      providers =
        {
          openrouter.settings.apiKey = openrouterKey;

          picks = {
            name = "★ Picks";
            canonical = "openrouter"; # same client, caching and usage reporting as openrouter/*
            settings.apiKey = openrouterKey;
            models =
              lib.mapAttrs (_: p: {
                inherit (p) name;
                modelID = p.id;
                body.models = [p.id] ++ p.fallback;
                cost =
                  {inherit (p.cost) input output;}
                  // lib.optionalAttrs (p.cost ? cacheRead) {
                    cache =
                      {read = p.cost.cacheRead;}
                      // lib.optionalAttrs (p.cost ? cacheWrite) {write = p.cost.cacheWrite;};
                  };
              })
              picks;
          };

          ollama.models = lib.mapAttrs (_: toolModel localContext) localModels;
        }
        // lib.mapAttrs (_: e: {
          inherit (e) name;
          package = "@opencode/ai/providers/openai-compatible";
          settings = {
            inherit (e) baseURL;
            apiKey = e.apiKey or "none";
          };
          models = lib.mapAttrs (_: toolModel (e.context or 32768)) e.models;
        })
        lanEndpoints;
    };
  };
}
