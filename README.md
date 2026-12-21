# Instagram Winner App

iOS app built with SwiftUI. Requires Xcode 16 or later; runs on iOS 17 and later.

## Run it

1. Open `WinnerApp.xcodeproj` in Xcode.
2. Pick an iPhone simulator and press Run.

To run on a real iPhone, open the target's Signing & Capabilities tab, choose
your team, and replace the placeholder bundle identifier `com.example.WinnerApp`.

Files added to the `WinnerApp/` folder are picked up by the project automatically.

## Load comments from Instagram

The app reads comments from posts of your own Instagram business or creator
account. It needs an access token from the Meta App Dashboard, under
Instagram > API setup with Instagram login > Generate access tokens.

Tap "Φόρτωση σχολίων από Instagram" and paste the token there. It is kept in the
iPhone's Keychain. Never commit a token to this repo.
