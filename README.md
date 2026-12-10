# Dayglass

Dayglass is a native SwiftUI day clock for iPad and iPhone running iOS or iPadOS 17 or later. Sand moves from the upper chamber into the lower one throughout the local calendar day. On an ordinary day the lower chamber holds 25% of the sand at 06:00, 50% at noon and 75% at 18:00. It resets at midnight. On a clock-change day the calculation uses the actual time between the two local midnights.

## Run on an iPad simulator

1. Extract the project and open `Dayglass.xcodeproj` in Xcode 16 or later.
2. Select the **Dayglass** scheme and an **iPad Simulator** destination. Press **⌘R**.
3. In the app, open the sliders button to set when daytime and nighttime begin. The initial schedule uses 07:00 and 19:00 local time. Alternatively, select **Sunrise & sunset**, tap **Use current location**, then **Done**. Dayglass calculates sun times on-device from the saved approximate location. Update the location after travelling.
4. On the simulator or iPad Home Screen, touch and hold an empty area, choose **Edit → Add Widget** (or **+** on earlier releases), search for **Dayglass** and select a size. Launch the app once first.

For a quick visual comparison in Xcode, open `Dayglass/ContentView.swift` and show the Canvas. The two previews display midday and night.

## Run on a physical iPad

1. Select the blue **Dayglass** project, then the **project** itself under **PROJECT**. In **Build Settings**, search for `DAYGLASS_BUNDLE_ID` and replace `com.example.dayglass` with a unique identifier you control for both Debug and Release. The widget identifier and App Group derive from this setting.
2. Under **TARGETS**, open **Signing & Capabilities** for **Dayglass** and **DayglassWidget**. Select the same development team on both targets and enable automatic signing.
3. Confirm both targets have access to the same App Group, `group.<your bundle identifier>`. If the group needs registering, register it with your development team and assign it to both App IDs. The App Group shares lighting settings with the widget.
4. Select the paired iPad as the run destination and press **⌘R**.

## App and widget behaviour

- The app draws a live falling sand stream. The amount of sand in either chamber is based on local time, so closing and reopening the app catches up immediately.
- Day and night change the colours and sun/moon indicator. The sand continues through both phases. Reduce Motion shows a still stream with the current fill level.
- The small widget shows the fraction of the day elapsed. The medium widget adds a system-rendered countdown to midnight. Both show the next lighting change and use scheduled sand snapshots roughly every 15 minutes, with entries at midnight and at lighting transitions. iPadOS controls when it displays them.
- No third-party packages, server or API keys are required.
