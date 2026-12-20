# A JDK's commands on their own. On macOS the JDK's bin/ is a symlink into
# Library/Java/JavaVirtualMachines, and symlinkJoin cannot merge a directory
# that is a link with the bin/ of other packages.
{ runCommand, jdk }:
runCommand "java-bin-${jdk.version}"
  {
    meta = {
      inherit (jdk.meta) license platforms;
      description = "The commands of a JDK, as plain links";
    };
  }
  ''
    mkdir -p "$out/bin"
    ln -s ${jdk}/bin/* "$out/bin/"
  ''
