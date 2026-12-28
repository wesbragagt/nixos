{
  fetchFromGitHub,
  lib,
  rustPlatform,
}:

rustPlatform.buildRustPackage {
  pname = "bitwarden-ssh-agent";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "wesbragagt";
    repo = "bitwarden-ssh-agent";
    rev = "a259e550891b9fe682a50e98837186590abc8fc7";
    hash = "sha256-+YQR6YLxf2pPzF7z85Ky5thwsep5KW9FYn9eqYe5K3c=";
  };

  cargoHash = "sha256-/Q0ZW2SsQqshJDegTvrWstFEs7LNnWsjXfu/BOWyqQk=";

  meta = {
    description = "Headless SSH agent backed by a Bitwarden vault";
    homepage = "https://github.com/wesbragagt/bitwarden-ssh-agent";
    mainProgram = "bitwarden-ssh-agent";
    platforms = lib.platforms.linux;
  };
}
