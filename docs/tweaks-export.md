**Last Updated**: 2026-12-03 · **Tokens Used**: 130.2M · **Check**: [Garage Design](https://claude.ai/artifact/3ZJBxuALy947Q1bvTKBu7W)

# Garage Tweaks

2026-11-19

Status Key: [ ] Open, [~] In Progress, [x] Done, [?] Needs Decision

## Home

## Drive

[~] New request: i noticed the fuel gauge goes all over the place when driving it’s not an accurate cause it jumps.

> **Pending Test & Approval.** Built (862b731). The truck's fuel level swings as fuel sloshes in the tank, so the Fuel gauge now shows the average of the last 2 minutes instead of each reading. It will move slowly, not jump. Not yet tried in the truck.

[~] Trips save and close automatically, without tapping End trip, with a CarPlay trip summary after a drive

I noticed when i navigated away from the app on carplay, it ended my trip when i went back to it  so better but i got two trip summaries throughout my single trip.

Yes, also allow it to be in other apps and still hold the trip. Anyway for the adaptor to see if the car engine is turned off? I’ll usually turn off the car and sit in it for a moment with accessory mode activated. Maybe then is when the trip summary can trigger if the device see the state of the engine.

The recent fix worked! It doesn’t end the trip when i toggle away in carplay, although could we reduce the accessory mode timer? a minute is long and any garage designs for the trip summary? right now it’s bland.

Yeah i don’t have auto start/stop so the 5s at 0rpm makes sense could even do 3s and get rid of the 12s of the truck not answering. Seems more efficient that way.

> **Pending Test & Approval.** Built (862b731): 3 s at 0 RPM while stopped ends the trip, and the 12 s "truck not answering" rule is gone. One catch from today's log: in accessory mode the truck doesn't report 0 RPM, it answers "NO DATA". Garage now treats that answer as 0 RPM, so accessory mode still ends the trip in about 3 s. Switching to other CarPlay apps already holds the trip (worked today). Earlier work: 1dc596f, 7ddb353, 37c9075. Not yet tried in the truck.

[~] CarPlay trip summary: Garage designs, right now it's bland

Let’s go with option C! Anyway to have mpg, my truck displays it but curious if that’s possible.

> **Pending Test & Approval.** Built option C (862b731), with mpg. The pop-up reads "11.9 mi · 28 min", then "Isla · Avg 25 mph · 24 mpg · Ended 6:15 AM", with Trip Log and Done. Trip Log opens a screen with every number: distance, time, average, top speed, mpg, fuel used and end time. Mpg comes from the fuel the truck reports burning (fuel rate, or air flow if that's missing), so it should land close to the truck's own trip mpg. A trip under half a mile shows no mpg. The alert's layout is CarPlay's own, so it may wrap differently than the mockup. Not yet seen on a car screen. A live mpg dial is possible too if you want one.

[~] CarPlay manifold pressure and boost show a dash

> The truck is not returning manifold pressure, and boost is calculated from it. Not a CarPlay display bug. Check after the freezing is fixed.

Still not displaying, does the adaptor/truck not provide this data?

> Likely the truck: barometric pressure reads fine the same way, but nothing comes back for manifold pressure. Not proven yet, and it could offer it under another code. Added (4bdf95e): on connect, the CarPlay Log now lists every reading the truck says it supports ("truck supports PIDs: …"). Send me the log after your next drive and I'll check.

Here is the log for today’s drive:

> Condensed by Claude (2026-12-03): 106 lines cut to the ones that mattered. The rest were 30 s CarPlay refresh reports, all normal (about 40 dial updates per 30 s, truck data under 2 s old).

Dec 3 05:47:09  adapter connected

Dec 3 05:47:18  truck supports PIDs: 01 03 04 05 06 07 0C 0D 0E 0F 10 11 13 1C 1F 20 21 2E 2F 30 31 33 34 35 3C 3E 40 41 42 43 44 45 46 47 49 4A 4C 4D 4E 51 53 55 56 5C 5E 60 62 63 65 67 68 6D 70 77 80 87 8E 9D 9E A0

Dec 3 05:47:52–06:12:17  CarPlay in other apps three times (05:47:52–05:48:10, 05:56:23–06:04:28, 06:12:00–06:12:17); trip and truck data kept going

Dec 3 06:15:14  no truck data for 10 s while the app was running

Dec 3 06:15:33  closing trip: engine off (car stopped answering)

Dec 3 06:15:33  trip saved: 11.9 mi, last moving 06:14:35

Dec 3 06:17:35  CarPlay screen disconnected

Dec 3 06:18:11  adapter lost the connection

> **Pending Test & Approval.** Built (37c9075). Your log answered it: the truck doesn't offer manifold pressure under the usual code (0B), but does under the wide-range one made for turbo engines (87). Garage now reads that, so Manifold and Boost should show numbers. Not yet tried in the truck.

Sweet will check this on the next drive.

## Care

## Manuals

## Log

## Settings

[?] Set Up TestFlight

> From the roadmap. It installs the app without the cable, but each build expires after 90 days. I haven't confirmed how CarPlay works with it. Skip it for now (my suggestion), or set it up? Setup needs your Apple account.

## Finished

[x] Drive: CarPlay gauges: use more of the screen, with the same number in each row

> Done: each CarPlay gauge tab (Engine, Drive) is a grid of eight dials, two rows of four, sized by CarPlay. Confirmed by Van 2026-12-01 ("layout looks great"). Commits b1973af, 0703021. Code: ios/Garage/CarPlay/CarPlaySceneDelegate.swift (grid templates), ios/Garage/CarPlay/GaugeImage.swift (dial drawing), ios/Packages/GarageCore/OBD/CarPlayGauge.swift (which dials). The request for smaller numbers inside each dial is a separate open item under Drive.

[x] Drive: CarPlay dials freeze

> Done: CarPlay gauges now update during a drive; each refresh replaces the whole set of dials, and a connection log records refreshes, tab changes, truck silence and trip closes. Confirmed by Van 2026-12-02 ("Looks good to me now gauges do seem to update in carplay, slight delay now"). The slight delay is not yet addressed. The 12-02 log showed about 40 dial updates per 30 s with truck data usually under 2 s old. Commits 3b4c8d0, a63788f. Code: ios/Garage/CarPlay/CarPlaySceneDelegate.swift, ios/Garage/Data/DiagnosticsLog.swift. The "trips end early" half of this item continues under the trips item in Drive (1dc596f).

[x] Home: Can you rename My Garage to Garage at the top

> Done: the Home screen title reads "Garage". Confirmed by Van 2026-12-02. Commit 4158808. Code: ios/Garage/Features/Home/HomeView.swift.

[x] Home: Also can the app icon logo change? the main design should be a white and the background should be a charcoal black

> Done: same logo, recoloured to white on a charcoal black gradient. Confirmed by Van 2026-12-02. Commit 4158808. File: ios/Garage/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png.

[x] Manuals: In the manual tab when I click on a manual at the top it currently says "Isla manual" could manual have a capital M so "Isla Manual"

> Done: the manual reader title reads "\<vehicle> Manual". Confirmed by Van 2026-12-02. Commit 4158808. Code: ios/Garage/Features/Manuals/ManualsView.swift.

[x] Manuals: You can also get rid of "Added \<Date> in the meta data. Just Owners Manual is fine.

> Done: the manual row shows just "Owners Manual" (the Edit Vehicle screen still shows the added date). Confirmed by Van 2026-12-02. Commit 4158808. Code: ios/Garage/Features/Manuals/ManualsView.swift.

[x] Settings: any title that has the second word lower case can you make the first letter uppercase?

> Done: Settings titles capitalised (buttons and titles outside Settings unchanged). Confirmed by Van 2026-12-02, with one addition built the same day: the Vehicles section header no longer says "tap one to edit" (not yet seen on the phone). Commits 4158808, b6fa4f7. Code: ios/Garage/Features/Settings/.

[x] Drive: CarPlay gauges: make the number inside each dial slightly smaller and make the text first letter capital (Engine Temperature, etc)

> Done: dial numbers about 13% smaller; labels capitalised (Engine Temperature, Oil Temperature, with Engine Temp or Oil Temp when space is short). Confirmed by Van 2026-12-03 ("This is good"). Van asked whether the gauges can be bigger: not on CarPlay's grid, which sets each button's size itself, and CarPlay's other screens show smaller pictures. Commit 4158808. Code: ios/Garage/CarPlay/GaugeImage.swift, ios/Packages/GarageCore/Sources/GarageCore/OBD/CarPlayGauge.swift.

[x] Settings: is simulated drive still needed since we have the adaptor now?

> Done: the Simulated drive switch is removed; Garage always reads the real adapter (the simulator stays only for the -demo launch flag and tests). Confirmed by Van 2026-12-03. Commit b6fa4f7. Code: ios/Garage/Features/Settings/ (Drive Data screen), AppServices.wantsSimulator.

[x] Settings: Change connection log to "Carplay Log"

> Done: renamed to "CarPlay Log" under Settings > Drive Data. Confirmed by Van 2026-12-03. Commit 4158808. Code: ios/Garage/Features/Settings/.
