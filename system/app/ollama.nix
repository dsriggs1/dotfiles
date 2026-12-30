{pkgs, ...}: {
  services.ollama = {
    enable = true;
    package = pkgs.ollama-rocm; # Use AMD Radeon 780M GPU acceleration
    # Ollama will be available at http://localhost:11434

    # The 780M (gfx1103) isn't on ROCm's supported list; report it as gfx1102,
    # which shares the same RDNA3 ISA.
    rocmOverrideGfx = "11.0.2";

    environmentVariables = {
      # Ollama skips integrated GPUs by default and falls back to CPU.
      OLLAMA_IGPU_ENABLE = "1";
      # Agentic tools (opencode) need far more than the 4096-token default.
      OLLAMA_CONTEXT_LENGTH = "32768";
    };

    # Tool-calling models for opencode's `local` tier (see user/app/opencode/).
    # Pulled by ollama-model-loader.service after ollama starts.
    loadModels = [
      "qwen3.5:9b"
      "qwen3.5:4b"
    ];
  };

  # Open firewall for Ollama API (optional - only if you want remote access)
  # networking.firewall.allowedTCPPorts = [ 11434 ];
}
