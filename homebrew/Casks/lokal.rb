# Source of truth for the Lokal cask. The release workflow updates version and sha256 and
# mirrors this file verbatim to https://github.com/sigurdarson/homebrew-tap/blob/main/Casks/lokal.rb.
# Do not edit the copy in the tap.
cask "lokal" do
  version "0.1.1"
  sha256 "b7e96991d1d6ae176d14512b5d5eec8a0c22e05c2458864610c653235bd93b91"

  url "https://github.com/sigurdarson/lokal/releases/download/v#{version}/Lokal-#{version}.dmg"
  name "Lokal"
  desc "Menu bar app that shows what is running on localhost"
  homepage "https://lokal.sigurdarson.is/"

  livecheck do
    url "https://lokal.sigurdarson.is/appcast.xml"
    strategy :sparkle, &:short_version
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :sequoia

  app "Lokal.app"

  zap trash: [
    "~/Library/Application Support/Lokal",
    "~/Library/Caches/is.sigurdarson.lokal",
    "~/Library/HTTPStorages/is.sigurdarson.lokal",
    "~/Library/Preferences/is.sigurdarson.lokal.plist",
  ]
end
