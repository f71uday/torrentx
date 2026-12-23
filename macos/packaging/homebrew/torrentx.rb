# Homebrew Cask template for f71uday/homebrew-tap (Casks/torrentx.rb).
# CI automatically renders and pushes this file on every v* tag when
# secrets.HOMEBREW_TAP_TOKEN is configured.
cask "torrentx" do
  version "1.0.1"
  sha256 "REPLACE_WITH_SHA256_FROM_RELEASE"

  url "https://github.com/f71uday/torrentx/releases/download/v#{version}/TorrentX-#{version}-macos.zip"
  name "TorrentX"
  desc "Cross-platform BitTorrent client powered by libtorrent 2.1.1 with in-app streaming"
  homepage "https://github.com/f71uday/torrentx"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :monterey"

  app "torrentx.app"

  zap trash: [
    "~/Library/Application Support/com.torrentx.torrentx",
    "~/Library/Caches/com.torrentx.torrentx",
    "~/Library/Preferences/com.torrentx.torrentx.plist",
    "~/Library/Saved Application State/com.torrentx.torrentx.savedState",
  ]

  caveats <<~EOS
    This build is currently unsigned and not notarized.
    If macOS Gatekeeper blocks TorrentX on first launch, run:
      xattr -cr /Applications/torrentx.app
    or allow it in System Settings → Privacy & Security → Open Anyway.
  EOS
end
