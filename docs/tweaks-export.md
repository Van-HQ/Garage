**Last Updated**: 2026-12-02 · **Tokens Used**: 128.1M · **Check**: [Garage Design](https://claude.ai/artifact/3ZJBxuALy947Q1bvTKBu7W)

# Garage Tweaks

2026-11-19

Status Key: [ ] Open, [~] In Progress, [x] Done, [?] Needs Decision

## Home

## Drive

[~] Trips save and close automatically, without tapping End trip, with a CarPlay trip summary after a drive

I noticed when i navigated away from the app on carplay, it ended my trip when i went back to it  so better but i got two trip summaries throughout my single trip.

Yes, also allow it to be in other apps and still hold the trip. Anyway for the adaptor to see if the car engine is turned off? I’ll usually turn off the car and sit in it for a moment with accessory mode activated. Maybe then is when the trip summary can trigger if the device see the state of the engine.

> **Pending Test & Approval.** Built (1dc596f, 7ddb353). A dropped adapter no longer ends the trip: GPS keeps running, Garage retries every 15 s, and the trip ends only if driving doesn't resume within 3 minutes. Garage can now use Bluetooth while you're in other apps. Engine off ends the trip while stopped: after about 10 s of 0 RPM, or about 30 s of the truck answering nothing. The "Trip complete" pop-up then shows on CarPlay if it's still up (such as in accessory mode), otherwise next time it connects. Stop / End trip still ends it at once. 107 tests and the iPhone build passed; not tried in the truck. I'm assuming your truck has no engine auto stop-start at lights; if it does, tell me. Test: (1) switch to other CarPlay apps mid-drive and check you get one trip; (2) at the end, turn the engine off, sit in accessory mode for a minute and watch for the pop-up; then send the CarPlay Log.

[ ] CarPlay manifold pressure and boost show a dash

> The truck is not returning manifold pressure, and boost is calculated from it. Not a CarPlay display bug. Check after the freezing is fixed.

Still not displaying, does the adaptor/truck not provide this data?

> Likely the truck: barometric pressure reads fine the same way, but nothing comes back for manifold pressure. Not proven yet, and it could offer it under another code. Added (4bdf95e): on connect, the CarPlay Log now lists every reading the truck says it supports ("truck supports PIDs: …"). Send me the log after your next drive and I'll check.

Will check this tomorrow (12/3).

[~] CarPlay gauges: make the number inside each dial slightly smaller and make the text first letter capital (Engine Temperature, etc)

> **Pending Test & Approval.** Built (4158808). Numbers are about 13% smaller. Labels capitalise each word (Engine Temperature, Oil Temperature, Air Flow…); if a long one doesn't fit, CarPlay shows Engine Temp or Oil Temp. Units such as psi and mi stay lowercase. Not yet seen on a car screen.

## Care

## Manuals

## Log

## Settings

[~] is simulated drive still needed since we have the adaptor now?

Yes, remove it.

> **Pending Test & Approval.** Built (b6fa4f7). The Simulated drive switch is gone; Garage always reads the real adapter.

[~] Change connection log to "Carplay Log"

> **Pending Test & Approval.** Built (4158808). Renamed to "CarPlay Log" (Apple's spelling) under Settings > Drive Data.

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

[x] Drive: CarPlay: add oil temp, air flow, manifold pressure, barometric pressure, boost, fuel rate and engine temp, with no speed or RPM

> Done: Engine and Drive tabs of eight dials each, with no speed or RPM; labels later capitalised. Manifold and boost still show a dash and are tracked as an open item under Drive. Confirmed by Van 2026-12-02. Commits 0703021, 4158808. Code: ios/Packages/GarageCore/Sources/GarageCore/OBD/CarPlayGauge.swift, ios/Garage/CarPlay/CarPlaySceneDelegate.swift.

[x] Manuals: In the manual tab when I click on a manual at the top it currently says "Isla manual" could manual have a capital M so "Isla Manual"

> Done: the manual reader title reads "\<vehicle> Manual". Confirmed by Van 2026-12-02. Commit 4158808. Code: ios/Garage/Features/Manuals/ManualsView.swift.

[x] Manuals: You can also get rid of "Added \<Date> in the meta data. Just Owners Manual is fine.

> Done: the manual row shows just "Owners Manual" (the Edit Vehicle screen still shows the added date). Confirmed by Van 2026-12-02. Commit 4158808. Code: ios/Garage/Features/Manuals/ManualsView.swift.

[x] Settings: any title that has the second word lower case can you make the first letter uppercase?

> Done: Settings titles capitalised (buttons and titles outside Settings unchanged). Confirmed by Van 2026-12-02, with one addition built the same day: the Vehicles section header no longer says "tap one to edit" (not yet seen on the phone). Commits 4158808, b6fa4f7. Code: ios/Garage/Features/Settings/.
