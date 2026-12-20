# The JDK's commands on their own. On macOS the JDK's bin/ is a symlink into
# Library/Java/JavaVirtualMachines, and symlinkJoin cannot merge a directory
# that is a link with the bin/ of other packages.
{ runCommand, jdk17_headless }:
runCommand "java-bin-${jdk17_headless.version}"
  {
    meta = {
      inherit (jdk17_headless.meta) license platforms;
      description = "Commands of the headless JDK 17, as plain links";
    };
  }
  ''
    mkdir -p "$out/bin"
    ln -s ${jdk17_headless}/bin/* "$out/bin/"
  ''
