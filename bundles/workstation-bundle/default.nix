# A desk for data work: `analysis-bundle` with Emacs and VS Code, and on Macs Positron.
{
  name = "workstation-bundle";

  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
  system = import ./system-packages.nix;
}
