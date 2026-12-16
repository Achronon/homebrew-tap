cask "macgc" do
  version "0.2.0"
  sha256 "452799f8e45fab6fa2009330a6ddebce03e2c1efd26c36c1f616645acff73425"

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
