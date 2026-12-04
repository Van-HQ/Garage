**Last Updated**: 2026-12-04 · **Tokens Used**: 132.7M · **Check**: [Garage Design](https://claude.ai/artifact/3ZJBxuALy947Q1bvTKBu7W)

# Garage Tweaks

2026-11-19

Status Key: [ ] Open, [~] In Progress, [x] Done, [?] Needs Decision

## Home

## Drive

[~] New request: i noticed the fuel gauge goes all over the place when driving it’s not an accurate cause it jumps.

It’s more consistent but is a bit inaccurate, realistically i probably don’t need this one since it’s on my dash, but i don’t want an empty spot; anything we could put there? if not fuel is fine.

Lets do mpg and if i don't like we can go back to the fuel!

> **Pending Test & Approval.** Built (c66a4e7): the Fuel spot on the CarPlay Drive tab is now a Live MPG dial, miles per gallon right now from your speed and the fuel the truck reports burning. It reads 0 when stopped and 99 when coasting with the fuel cut off, so expect it to swing like the truck's own instant mpg. The truck is now asked for fuel rate every half second so the dial keeps up. Fuel stays in the code, so switching back is a one-line change. Not yet tried in the truck.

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

[x] Drive: Trips save and close automatically, without tapping End trip, with a CarPlay trip summary after a drive

> Done: trips close on their own. Switching to other CarPlay apps holds the trip; a dropped adapter holds it and retries; 3 minutes stopped closes it; engine off while stopped (0 RPM, or the truck's "NO DATA" in accessory mode) closes it after 3 s. Confirmed by Van 2026-12-04 ("It worked!", though it seemed longer than 3 s). Follow-up built the same day, not yet tested: the check runs every second instead of every 5 s. Van's summary notes (centring, missing space, mpg) moved to the trip summary item. Commits 1dc596f, 7ddb353, 37c9075, 862b731, 43659d4. Code: ios/Packages/GarageCore/Sources/GarageCore/OBD/TripRecorder.swift (engineOff), ios/Packages/GarageCore/Sources/GarageCore/OBD/ELM327Source.swift (NO DATA as 0 RPM), ios/Garage/Data/TripController.swift (closeIdleTrip).

[x] Drive: CarPlay manifold pressure and boost show a dash

> Done: the truck doesn't answer the usual manifold pressure code (0B) but does answer the wide-range one (87), found from the supported-PID list added to the CarPlay Log. Manifold and Boost now read it. Confirmed by Van 2026-12-04 ("Worked great, clear it"). Commits 4bdf95e (PID list in the log), 37c9075. Code: ios/Packages/GarageCore/Sources/GarageCore/OBD/OBDPID.swift (manifoldPressure), ios/Packages/GarageCore/Sources/GarageCore/OBD/CarPlayGauge.swift.

[x] Drive: CarPlay trip summary: Garage designs, right now it's bland

> Done: design option C from Garage Design. After a drive, CarPlay pops up one centred line, e.g. "11.9 mi · 28 min · Isla · Avg 25 mph · 24 mpg · Ended 6:15 AM", with Trip Log (a screen with every number: distance, time, average, top speed, mpg, fuel used, end time) and Done. Mpg comes from fuel burned during the trip (fuel rate, or air flow if missing). A line break in the alert was ignored by CarPlay, so it became one line. Confirmed by Van 2026-12-04 ("Got it! Clear it"). Commits 862b731, 43659d4. Code: ios/Garage/CarPlay/CarPlaySceneDelegate.swift (presentNextModal, tripLogTemplate), ios/Packages/GarageCore/Sources/GarageCore/OBD/TripSummary.swift, TripRecorder.swift (fuelUsedGallons, mpg).

[x] Settings: Can you match the settings layout? most of it is matched with the 2nd image except the first row. The first is Garage, the second is Forge.

> Done: the Settings top row matches Forge: initial in a ringed circle and a name, no email. The name is set on the Account screen and kept on the phone (no backend change); until set, the row reads "Your profile". Confirmed by Van 2026-12-04 ("Looks good, clear it"). Commit 43659d4. Code: ios/Garage/Features/Settings/SettingsView.swift (profileCard, AccountSettingsView).
