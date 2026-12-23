{ lib, pkgs, config, repoRoot, ... }:
let
  cfg = config.wes.omp;
  ompPkg = pkgs.callPackage ../../pkgs/pi-coding-agent {
    bun-bin-1_4_4 = pkgs.callPackage ../../pkgs/bun-bin-1_4_4 { };
  };

  agentsLink = lib.optionalAttrs (builtins.pathExists ./config/agents) (lib.mapAttrs' (name: _: lib.nameValuePair ".omp/agent/agents/${name}" {
    source = config.lib.file.mkOutOfStoreSymlink "${cfg.configRoot}/agents/${name}";
  }) (builtins.readDir ./config/agents));

  # Expose the shared verifier when there is no OMP agents directory.
  verifierAgentLink = lib.optionalAttrs (!builtins.pathExists ./config/agents) {
    ".omp/agent/agents/verifier.md".source =
      config.lib.file.mkOutOfStoreSymlink "${repoRoot}/home/claude/config/agents/verifier.md";
  };

  yamlFormat = pkgs.formats.yaml { };

  # Preserve ccflare's discovery metadata for models missing from OMP's catalog.
  ccflareMetadata = {
    reasoning = true;
    supportsTools = true;
    contextWindow = 128000;
    maxTokens = 8192;
    input = [ "text" "image" ];
    thinking = {
      mode = "effort";
      efforts = [ "low" "medium" "high" "xhigh" "max" ];
    };
  };
  modelMetadata = {
    "gpt-6.3-astra" = ccflareMetadata // { name = "GPT-6.3 Astra"; };
    "gpt-6.2-sol" = ccflareMetadata // { name = "GPT-6.2 Sol"; };
    "gpt-6-luna" = {
      name = "GPT-6 Luna";
      reasoning = true;
      supportsTools = true;
      contextWindow = 1050000;
      maxTokens = 128000;
      input = [ "text" "image" ];
      thinking = {
        mode = "effort";
        efforts = [ "minimal" "low" "medium" "high" "xhigh" "max" ];
      };
      cost = {
        input = 0.1;
        output = 0.5;
        cacheRead = 0.01;
        cacheWrite = 0.125;
      };
    };
  };

  modelsFile = yamlFormat.generate "omp-models.yml" {
    providers.ccflare = {
      inherit (config.wes.ccflare) baseUrl apiKey;
      api = "anthropic-messages";
      models = map (id: { inherit id; } // (modelMetadata.${id} or { })) [
        "gpt-6.3-astra"
        "gpt-6.2-sol"
        "gpt-6.1-terra"
        "gpt-6-luna"
      ];
    };
  };
in
{
  options.wes.omp = {
    enable = lib.mkEnableOption "repo-managed OMP (Oh My Pi) agent config";

    configRoot = lib.mkOption {
      type = lib.types.str;
      default = "${repoRoot}/home/omp/config";
      description = "Repo-managed OMP agent config root.";
    };

  };

  config = lib.mkIf cfg.enable {

    home.packages = [ ompPkg ];

    home.file = {
      ".omp/agent/config.yml".source =
        config.lib.file.mkOutOfStoreSymlink "${cfg.configRoot}/config.yml";
      ".omp/agent/models.yml".source = modelsFile;
      ".omp/agent/AGENTS.md".source =
        config.lib.file.mkOutOfStoreSymlink "${repoRoot}/home/agents/AGENTS.md";
    }
    // agentsLink
    // verifierAgentLink
    // {
      # One skills dir for both harnesses: repo skills plus anything installed into Claude.
      ".omp/agent/skills".source =
        config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.claude/skills";
    };

    # OMP writes runtime files (config.yml updates, dbs) into ~/.omp/agent.
    # Drop any pre-existing plain files so home-manager can take over the
    # mutable out-of-store symlinks without a checkLinkTargets clobber error.
    home.activation.removeLegacyOmpConfig = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      for f in config.yml models.yml AGENTS.md; do
        target="$HOME/.omp/agent/$f"
        if [ -e "$target" ] && [ ! -L "$target" ]; then
          $DRY_RUN_CMD rm -f "$target"
        fi
      done
      if [ -d "$HOME/.omp/agent/skills" ] && [ ! -L "$HOME/.omp/agent/skills" ]; then
        $DRY_RUN_CMD rm -rf "$HOME/.omp/agent/skills"
      fi
    '';
  };
}
