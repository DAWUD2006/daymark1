# Daymark

An original SwiftUI calendar for iPhone (iOS 17+). It reads and writes the iPhone's own calendars.

## Features
- Month, week, day and agenda views
- Create, edit and delete events; all-day, repeat, reminder, location, notes
- Search (one year back and ahead)
- Show or hide individual calendars

## Status
Not yet compiled or run. Expect that the first build may need fixes.

## Get an IPA without a Mac
1. Create a GitHub repository and upload everything in this folder, including the hidden `.github` folder.
2. Open the Actions tab and run "Build Daymark".
3. Download `Daymark-unsigned-ipa` from the finished run, then sign it with your own certificate.
4. `simulator-screenshot` shows the app launched in a simulator.

If a step fails, send me the error lines from the log.

## With a Mac
Open `Daymark.xcodeproj` in Xcode 16 or later, pick your team, and run.

## Things to test
- Allow calendar access on first launch
- Add, edit and delete a single event and a repeating one
- Week and day views with overlapping events
- Hide a calendar and check its events disappear
