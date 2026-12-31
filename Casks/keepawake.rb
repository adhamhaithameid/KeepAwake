cask "keepawake" do
  version :latest
  sha256 :no_check

  url "https://github.com/adhamhaithameid/KeepAwake/releases/latest/download/KeepAwake-macOS.zip"
  name "KeepAwake"
  desc "Menu bar app that keeps your computer awake for a chosen time"
  homepage "https://github.com/adhamhaithameid/KeepAwake"

  auto_updates true
  depends_on macos: :ventura

  app "KeepAwake.app"

  zap trash: "~/Library/Preferences/com.adhamhaithameid.keepawake.plist"

  caveats <<~EOS
    KeepAwake is not notarized by Apple, so macOS blocks the first launch.
    Open it once, then allow it in System Settings > Privacy & Security.
  EOS
end
