cask "macgc" do
  version "0.4.1"
  sha256 "cb30dac1039ccbb128267366acda24b38686dc29c0f9caa028de66718e47172e"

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
