# Language models in Python and R, on your machine and through APIs. No models:
# you download those yourself. API keys come from your own environment.
{
  name = "llm-bundle";

  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
  system.tools = [
    "llama-cpp"
    "ollama"
  ];
}
