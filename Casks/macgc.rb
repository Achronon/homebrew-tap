cask "macgc" do
  version "0.2.0"
  sha256 "5c6afe1312c6d5e7ba92f337dd6ae3e235e3df8419a01ec60bfb67c0cca2d9e5"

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
