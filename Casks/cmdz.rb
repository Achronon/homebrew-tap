cask "cmdz" do
  version "0.1.0"
  sha256 "7d7c8231646b429899887b38c5d81473d38e90a854460f384f2843d6bc2168e9"

  url "https://github.com/Achronon/cmdz-releases/releases/download/v#{version}/CmdZ-#{version}.dmg"
  name "CmdZ"
  desc "Encrypted macOS backup, Migration Assistant restore, and recovery readiness suite"
  homepage "https://github.com/Achronon/cmdz-releases"

  livecheck do
    url "https://raw.githubusercontent.com/Achronon/cmdz-releases/main/appcast.xml"
    strategy :sparkle, &:short_version
  end

  auto_updates true
  depends_on macos: ">= :sonoma"

  app "CmdZ.app"
  binary "#{appdir}/CmdZ.app/Contents/Helpers/cmdz"

  uninstall launchctl: [
              "com.achronon.cmdz.daemon",
              "com.achronon.cmdz.agent",
            ],
            quit:      "com.achronon.cmdz.app"

  zap trash: [
    "~/.config/cmdz",
    "~/Library/Application Support/CmdZ",
    "~/Library/Caches/com.achronon.cmdz.app",
    "~/Library/HTTPStorages/com.achronon.cmdz.app",
    "~/Library/Logs/CmdZ",
    "~/Library/Preferences/com.achronon.cmdz.app.plist",
    "~/Library/Saved Application State/com.achronon.cmdz.app.savedState",
  ]
end
