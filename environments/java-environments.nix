# Every Java environment. A bundle picks one by name.
#
# These are Azul's free builds of OpenJDK (Zulu), so a security update does not
# have to wait for nixpkgs, and every system has the same version. To switch to
# another, see "Change the Java version" in README.md.
#
#   version   the Java version
#   zulu      Azul's number for the build
#   hashes    the sha256 of each system's download
{
  java17 = {
    version = "17.0.21.1";
    zulu = "17.70.201";
    hashes = {
      aarch64-darwin = "sha256:098dbf65069d8e0886aaa7f1fd90adc8d8e41e4b80a1bca8d88e308f3c91f97c";
      aarch64-linux = "sha256:bf8a41fb9d469e6d645cd64d9bd4726a35d496ff821e812c42046e6fe77b4587";
      x86_64-darwin = "sha256:7390536cc1fc2105d26885e0a8f272ebe8e7f975f68dace4c6d0924895cff3ec";
      x86_64-linux = "sha256:2837aee74267e02106ee6006809bb0de23ccfa43bf5005621517194b79975695";
    };
  };
  java21 = {
    version = "21.0.13.1";
    zulu = "21.54.201";
    hashes = {
      aarch64-darwin = "sha256:f6422095eb0d21b6d974cb5af85c121728dfe4bbda0108b1420978e793575adc";
      aarch64-linux = "sha256:7a4683412f5eeee90261ac7eda8d7a96076d794656cb5078d8f0fb38bf2db554";
      x86_64-darwin = "sha256:1a70bba2c5c1d47752cfffb4149d426009944dee6beceac1bfd6d5c13f89a82f";
      x86_64-linux = "sha256:510696f7da795e08b48432268173b060a49a6a3b05430690e776b5f3ddecac5e";
    };
  };
  java25 = {
    version = "25.0.5.1";
    zulu = "25.38.201";
    hashes = {
      aarch64-darwin = "sha256:249d560d50703f71ae7c4f90c872a6e9c691e6207845786d5b18fd28d30b8fa3";
      aarch64-linux = "sha256:7f0c356813de315dbac44d1a2a2d61a5cab9d6ac8f2cdff6e32c994be5c02da1";
      x86_64-darwin = "sha256:3f73b7ca70425d79fb9c5c697b92248731a13d43ff96d41bc74a56778e25e846";
      x86_64-linux = "sha256:fc7a3d9396b443134666b9cf7cd946b532dc1781f5350c725849ac50d16a7198";
    };
  };
}
