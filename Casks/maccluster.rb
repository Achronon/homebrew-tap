cask "maccluster" do
  version "0.3.1"
  sha256 "56fa2c08b0e2dafca121e5500e9f8db1502376dcfc82d4faac364f63051d0757"

  url "https://github.com/Achronon/maccluster-releases/releases/download/v#{version}/MacCluster-#{version}.dmg"
  name "MacCluster"
  desc "2-Mac SSH orchestrator and desktop monitor for coding agent sessions"
  homepage "https://github.com/Achronon/maccluster-releases"

  livecheck do
    url "https://raw.githubusercontent.com/Achronon/maccluster-releases/main/appcast.xml"
    strategy :sparkle, &:short_version
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "MacCluster.app"
  binary "#{appdir}/MacCluster.app/Contents/Helpers/maccluster"

  uninstall launchctl: "com.achronon.maccluster.daemon",
            quit:      "com.achronon.maccluster"

  zap trash: [
    "~/.config/maccluster",
    "~/.local/state/maccluster",
    "~/Library/Caches/com.achronon.maccluster",
    "~/Library/HTTPStorages/com.achronon.maccluster",
    "~/Library/Logs/maccluster",
    "~/Library/Preferences/com.achronon.maccluster.plist",
    "~/Library/Saved Application State/com.achronon.maccluster.savedState",
  ]
end
