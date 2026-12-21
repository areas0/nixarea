{ pkgs-unstable, ... }:
{

  services.ollama = {
    enable = true;
    # ollama-cuda is the CUDA-enabled variant (pkgs-unstable.ollama is CPU-only).
    # As of 26.05 `acceleration` was removed — the package alone selects the backend.
    package = pkgs-unstable.ollama-cuda;
    # All interfaces so the Talos cluster (recipe hub) can reach it; the
    # firewall below restricts :11434 to the cluster node IPs.
    host = "0.0.0.0";
    port = 11434;
    environmentVariables = {
      OLLAMA_FLASH_ATTENTION = "1";
      # q8_0 KV cache ~halves attention VRAM at negligible quality cost;
      # buys ~2 GB headroom on 14B models against the 16 GB budget.
      OLLAMA_KV_CACHE_TYPE = "q8_0";
      OLLAMA_KEEP_ALIVE = "30m";
      # Default is 4096, which Open WebUI's system prompt + reasoning models
      # (gpt-oss) overflow, cutting the answer off mid-thought. Claude Code's
      # own requests start at ~73K tokens before any message (mostly tool
      # schemas); Ollama silently drops the middle of anything over the limit.
      # gemma4's KV cache is cheap (~8.5 KiB/token), 128K costs ~1 GiB.
      OLLAMA_CONTEXT_LENGTH = "131072";
      # One model in VRAM at a time. Without this, a request for a second model while the
      # first is busy gets split across CPU/GPU (seen: amad-vlm5 26 % CPU next to qwen3-vl)
      # instead of waiting; with it, Ollama queues the request and swaps models in seconds.
      OLLAMA_MAX_LOADED_MODELS = "1";
    };
  };

  # Generates the CDI spec (nvidia.com/gpu=all) from the driver in
  # hardware.nvidia.package; Docker 29 has CDI on by default.
  hardware.nvidia-container-toolkit.enable = true;

  # Speech-to-text (OpenAI-compatible /v1/audio/transcriptions) for the recipe
  # hub on the Talos cluster. Replaces the CPU container from
  # ~/repos/recipe-hub-mvp/compose.yaml, which must be stopped (same port).
  virtualisation.oci-containers = {
    backend = "docker";
    containers.speaches = {
      image = "ghcr.io/speaches-ai/speaches:latest-cuda";
      environment = {
        # Unload the Whisper model from VRAM after 10 min idle, so it doesn't
        # squat next to Ollama's OLLAMA_MAX_LOADED_MODELS=1 budget.
        WHISPER__TTL = "600";
      };
      volumes = [ "speaches-hf-cache:/home/ubuntu/.cache/huggingface/hub" ];
      extraOptions = [
        "--device=nvidia.com/gpu=all"
        # Host network instead of `-p 8000:8000`: Docker-published ports are
        # DNAT'd through FORWARD and never hit nixos-fw, so the source
        # restriction below would not apply. On the host network, uvicorn's
        # 0.0.0.0:8000 is guarded by the same INPUT rules as Ollama.
        "--network=host"
      ];
    };
  };

  # Ollama (11434) and Speaches (8000) are for the Talos cluster only. Pod egress
  # is masqueraded to the node IP by Cilium, then NATed again by pfSense to its
  # LAN address 192.168.1.47 before reaching this host.
  # -I puts these ahead of the allowedTCPPortRanges accepts: 8000 is inside the
  # Star Citizen 8000-8020 range in hosts/areas-workstation, which would
  # otherwise open it to the whole LAN. Inserted refuse first, then the
  # accepts above it. nixos-fw is flushed on every firewall (re)start, so this
  # is idempotent.
  networking.firewall.extraCommands = ''
    ip46tables -I nixos-fw -p tcp --dport 8000 ! -i lo -j nixos-fw-refuse
    # pfSense NATs the cluster subnet (192.168.2.0/24) to its LAN address
    # 192.168.1.47 on the way here (seen with tcpdump), so that is the only source
    # this host ever sees. pfSense itself limits it to 192.168.2.0/24 -> :11434/:8000.
    for src in 192.168.1.47; do
      iptables -I nixos-fw -p tcp -s "$src" -m multiport --dports 8000,11434 -j nixos-fw-accept
    done
  '';

}
