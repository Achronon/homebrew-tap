cask "macgc" do
  version "0.4.0"
  sha256 "6e7328e78f70add474dca670d3aeb5d910c63a6c16c3f63e63b99b401389b5e9"

  url "https://macgc.pages.dev/download/MacGC-#{version}.dmg"
  name "MacGC"
  desc "Finds what coding agents leave running and what it costs"
  homepage "https://macgc.pages.dev/"

  livecheck do
    url "https://macgc.pages.dev/appcast.xml"
    strategy :sparkle, &:short_version
  end

  auto_updates true
  depends_on macos: :sonoma

  app "MacGC.app"
  binary "#{appdir}/MacGC.app/Contents/Helpers/macgc"

  uninstall launchctl: "dev.macgc.sampler",
            quit:      "dev.macgc.app"

  zap trash: [
    "~/.config/macgc",
    "~/Library/Application Support/macgc",
    "~/Library/Caches/dev.macgc.app",
    "~/Library/HTTPStorages/dev.macgc.app",
    "~/Library/Logs/MacGC",
    "~/Library/Preferences/dev.macgc.app.plist",
    "~/Library/Saved Application State/dev.macgc.app.savedState",
  ]
end
