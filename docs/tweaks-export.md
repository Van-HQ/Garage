**Last Updated**: 2026-12-03 · **Tokens Used**: 129.3M · **Check**: [Garage Design](https://claude.ai/artifact/3ZJBxuALy947Q1bvTKBu7W)

# Garage Tweaks

2026-11-19

Status Key: [ ] Open, [~] In Progress, [x] Done, [?] Needs Decision

## Home

## Drive

[~] Trips save and close automatically, without tapping End trip, with a CarPlay trip summary after a drive

I noticed when i navigated away from the app on carplay, it ended my trip when i went back to it  so better but i got two trip summaries throughout my single trip.

Yes, also allow it to be in other apps and still hold the trip. Anyway for the adaptor to see if the car engine is turned off? I’ll usually turn off the car and sit in it for a moment with accessory mode activated. Maybe then is when the trip summary can trigger if the device see the state of the engine.

The recent fix worked! It doesn’t end the trip when i toggle away in carplay, although could we reduce the accessory mode timer? a minute is long and any garage designs for the trip summary? right now it’s bland.

> **Pending Test & Approval.** Updated (37c9075). Engine off now ends the trip after about 12 s of the truck answering nothing (was 30 s), or 5 s at 0 RPM, so the summary should come up sooner. Today's log: one trip through three switches to other CarPlay apps (one for 8 minutes), and it closed 31 s after the truck went quiet (11.9 mi). Earlier work: 1dc596f, 7ddb353. Not yet tried in the truck. If the adapter ever stalls 12 s while you're stopped, a drive could split in two; tell me if you see that. Trip summary designs are the next item.

[?] CarPlay trip summary: Garage designs, right now it's bland

> Three options on Garage Design, under "CarPlay trip summary · options". A: an info card with distance, time, average, top speed, fuel used and end time, with Trip Log and Done buttons. B: three big dials in the gauge style (distance, time, average). C: today's pop-up made sharper, with "11.9 mi · 28 min" as the headline and Trip Log and Done buttons. A and B open as a screen you close with Back; C stays a pop-up. The numbers are from today's drive; top speed and fuel are placeholders. Which one?

[~] CarPlay manifold pressure and boost show a dash

> The truck is not returning manifold pressure, and boost is calculated from it. Not a CarPlay display bug. Check after the freezing is fixed.

Still not displaying, does the adaptor/truck not provide this data?

> Likely the truck: barometric pressure reads fine the same way, but nothing comes back for manifold pressure. Not proven yet, and it could offer it under another code. Added (4bdf95e): on connect, the CarPlay Log now lists every reading the truck says it supports ("truck supports PIDs: …"). Send me the log after your next drive and I'll check.

Here is the log for today’s drive:

Dec 3 06:34:29  Phone screen active

Dec 3 06:34:29  Phone screen coming to the foreground

Dec 3 06:18:11  adapter lost the connection

Dec 3 06:17:35  CarPlay screen disconnected

Dec 3 06:17:35  CarPlay screen in the background

Dec 3 06:17:35  CarPlay screen inactive

Dec 3 06:17:27  CarPlay refresh: 12 updates (12 dials) in 30 s, truck data 145.2 s old

Dec 3 06:16:57  CarPlay refresh: 12 updates (12 dials) in 29 s, truck data 115.2 s old

Dec 3 06:16:27  CarPlay refresh: 12 updates (12 dials) in 29 s, truck data 85.2 s old

Dec 3 06:15:57  CarPlay refresh: 20 updates (63 dials) in 30 s, truck data 55.2 s old

Dec 3 06:15:33  trip saved: 11.9 mi, last moving 06:14:35

Dec 3 06:15:33  closing trip: engine off (car stopped answering)

Dec 3 06:15:32  CarPlay tab: Drive

Dec 3 06:15:32  CarPlay tab: Engine

Dec 3 06:15:31  CarPlay tab: Care

Dec 3 06:15:27  CarPlay refresh: 11 updates (11 dials) in 30 s, truck data 25.2 s old

Dec 3 06:15:14  no truck data for 10 s while the app was running

Dec 3 06:14:57  CarPlay refresh: 25 updates (47 dials) in 29 s, truck data 1.4 s old

Dec 3 06:14:27  CarPlay refresh: 42 updates (79 dials) in 29 s, truck data 0.8 s old

Dec 3 06:13:57  CarPlay refresh: 40 updates (79 dials) in 29 s, truck data 1.6 s old

Dec 3 06:13:27  CarPlay refresh: 44 updates (84 dials) in 29 s, truck data 0.4 s old

Dec 3 06:12:57  CarPlay refresh: 42 updates (81 dials) in 30 s, truck data 0.2 s old

Dec 3 06:12:27  CarPlay refresh: 40 updates (87 dials) in 29 s, truck data 1.1 s old

Dec 3 06:12:20  CarPlay tab: Engine

Dec 3 06:12:17  CarPlay screen active

Dec 3 06:12:17  CarPlay screen coming to the foreground

Dec 3 06:12:00  CarPlay screen in the background

Dec 3 06:12:00  CarPlay screen inactive

Dec 3 06:11:57  CarPlay refresh: 40 updates (74 dials) in 29 s, truck data 0.9 s old

Dec 3 06:11:27  CarPlay refresh: 41 updates (78 dials) in 29 s, truck data 0.6 s old

Dec 3 06:10:57  CarPlay refresh: 42 updates (91 dials) in 30 s, truck data 0.5 s old

Dec 3 06:10:27  CarPlay refresh: 43 updates (81 dials) in 29 s, truck data 1.3 s old

Dec 3 06:09:57  CarPlay refresh: 43 updates (90 dials) in 29 s, truck data 1.0 s old

Dec 3 06:09:27  CarPlay refresh: 41 updates (80 dials) in 29 s, truck data 2.0 s old

Dec 3 06:08:57  CarPlay refresh: 42 updates (78 dials) in 29 s, truck data 0.6 s old

Dec 3 06:08:27  CarPlay refresh: 38 updates (80 dials) in 29 s, truck data 0.5 s old

Dec 3 06:07:57  CarPlay refresh: 40 updates (74 dials) in 30 s, truck data 0.2 s old

Dec 3 06:07:27  CarPlay refresh: 40 updates (86 dials) in 29 s, truck data 1.0 s old

Dec 3 06:06:57  CarPlay refresh: 43 updates (97 dials) in 29 s, truck data 0.7 s old

Dec 3 06:06:27  CarPlay refresh: 41 updates (80 dials) in 30 s, truck data 0.5 s old

Dec 3 06:05:57  CarPlay refresh: 40 updates (77 dials) in 29 s, truck data 1.3 s old

Dec 3 06:05:27  CarPlay refresh: 42 updates (88 dials) in 29 s, truck data 1.0 s old

Dec 3 06:04:57  CarPlay refresh: 41 updates (87 dials) in 29 s, truck data 1.9 s old

Dec 3 06:04:28  CarPlay screen active

Dec 3 06:04:28  CarPlay screen coming to the foreground

Dec 3 06:04:27  CarPlay refresh: 40 updates (76 dials) in 29 s, truck data 0.6 s old

Dec 3 06:03:57  CarPlay refresh: 40 updates (93 dials) in 30 s, truck data 0.5 s old

Dec 3 06:03:27  CarPlay refresh: 35 updates (69 dials) in 30 s, truck data 0.2 s old

Dec 3 06:02:57  CarPlay refresh: 31 updates (55 dials) in 29 s, truck data 0.1 s old

Dec 3 06:02:27  CarPlay refresh: 41 updates (78 dials) in 29 s, truck data 0.9 s old

Dec 3 06:01:57  CarPlay refresh: 42 updates (84 dials) in 29 s, truck data 0.7 s old

Dec 3 06:01:27  CarPlay refresh: 40 updates (79 dials) in 29 s, truck data 1.6 s old

Dec 3 06:00:57  CarPlay refresh: 43 updates (88 dials) in 29 s, truck data 0.8 s old

Dec 3 06:00:27  CarPlay refresh: 26 updates (48 dials) in 29 s, truck data 0.6 s old

Dec 3 05:59:57  CarPlay refresh: 43 updates (77 dials) in 29 s, truck data 0.6 s old

Dec 3 05:59:27  CarPlay refresh: 41 updates (78 dials) in 30 s, truck data 0.5 s old

Dec 3 05:58:57  CarPlay refresh: 42 updates (79 dials) in 29 s, truck data 1.6 s old

Dec 3 05:58:27  CarPlay refresh: 40 updates (74 dials) in 29 s, truck data 0.3 s old

Dec 3 05:57:57  CarPlay refresh: 35 updates (64 dials) in 30 s, truck data 0.2 s old

Dec 3 05:57:27  CarPlay refresh: 39 updates (70 dials) in 29 s, truck data 1.0 s old

Dec 3 05:56:57  CarPlay refresh: 41 updates (91 dials) in 30 s, truck data 0.9 s old

Dec 3 05:56:27  CarPlay refresh: 34 updates (55 dials) in 29 s, truck data 0.6 s old

Dec 3 05:56:23  CarPlay screen in the background

Dec 3 05:56:23  CarPlay screen inactive

Dec 3 05:55:57  CarPlay refresh: 43 updates (94 dials) in 29 s, truck data 0.5 s old

Dec 3 05:55:39  CarPlay tab: Drive

Dec 3 05:55:27  CarPlay refresh: 39 updates (81 dials) in 29 s, truck data 1.4 s old

Dec 3 05:54:57  CarPlay refresh: 40 updates (83 dials) in 29 s, truck data 0.2 s old

Dec 3 05:54:27  CarPlay refresh: 40 updates (88 dials) in 30 s, truck data 0.1 s old

Dec 3 05:53:57  CarPlay refresh: 41 updates (80 dials) in 29 s, truck data 1.0 s old

Dec 3 05:53:27  CarPlay refresh: 37 updates (79 dials) in 29 s, truck data 0.8 s old

Dec 3 05:52:57  CarPlay refresh: 40 updates (83 dials) in 29 s, truck data 0.7 s old

Dec 3 05:52:27  CarPlay refresh: 36 updates (72 dials) in 30 s, truck data 0.4 s old

Dec 3 05:51:57  CarPlay refresh: 37 updates (80 dials) in 29 s, truck data 1.3 s old

Dec 3 05:51:27  CarPlay refresh: 31 updates (67 dials) in 29 s, truck data 1.0 s old

Dec 3 05:50:57  CarPlay refresh: 37 updates (79 dials) in 29 s, truck data 2.0 s old

Dec 3 05:50:27  CarPlay refresh: 39 updates (80 dials) in 29 s, truck data 0.5 s old

Dec 3 05:49:57  CarPlay refresh: 40 updates (86 dials) in 30 s, truck data 0.4 s old

Dec 3 05:49:27  CarPlay refresh: 40 updates (78 dials) in 29 s, truck data 1.1 s old

Dec 3 05:48:57  CarPlay refresh: 40 updates (91 dials) in 29 s, truck data 0.9 s old

Dec 3 05:48:27  CarPlay refresh: 41 updates (80 dials) in 29 s, truck data 0.7 s old

Dec 3 05:48:10  CarPlay screen active

Dec 3 05:48:10  CarPlay screen coming to the foreground

Dec 3 05:47:57  CarPlay refresh: 34 updates (70 dials) in 29 s, truck data 0.5 s old

Dec 3 05:47:52  CarPlay screen in the background

Dec 3 05:47:52  CarPlay screen inactive

Dec 3 05:47:49  Phone screen in the background

Dec 3 05:47:48  Phone screen inactive

Dec 3 05:47:27  CarPlay refresh: 32 updates (134 dials) in 31 s, truck data 1.3 s old

Dec 3 05:47:23  CarPlay tab: Engine

Dec 3 05:47:23  CarPlay tab: Drive

Dec 3 05:47:20  CarPlay tab: Engine

Dec 3 05:47:19  CarPlay tab: Care

Dec 3 05:47:18  CarPlay tab: Engine

Dec 3 05:47:18  truck supports PIDs: 01 03 04 05 06 07 0C 0D 0E 0F 10 11 13 1C 1F 20 21 2E 2F 30 31 33 34 35 3C 3E 40 41 42 43 44 45 46 47 49 4A 4C 4D 4E 51 53 55 56 5C 5E 60 62 63 65 67 68 6D 70 77 80 87 8E 9D 9E A0

Dec 3 05:47:17  CarPlay screen active

Dec 3 05:47:17  CarPlay screen coming to the foreground

Dec 3 05:47:13  CarPlay screen in the background

Dec 3 05:47:13  CarPlay screen inactive

Dec 3 05:47:09  adapter connected

Dec 3 05:47:03  Phone screen active

Dec 3 05:47:03  Phone screen coming to the foreground

Dec 3 05:47:03  Phone screen connected

Dec 3 05:46:57  CarPlay tab: Care

Dec 3 05:46:56  CarPlay screen active

Dec 3 05:46:56  CarPlay screen coming to the foreground

> **Pending Test & Approval.** Built (37c9075). Your log answered it: the truck doesn't offer manifold pressure under the usual code (0B), but does under the wide-range one made for turbo engines (87). Garage now reads that, so Manifold and Boost should show numbers. Not yet tried in the truck.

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
