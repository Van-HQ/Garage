# Garage
Vehicle maintenance tracker for my 2024 Toyota Tacoma TRD Sport and RAV4 XLE.

## Stack
- Web app: Next.js 16 + Supabase (SSR auth) + Vercel. Repo: Van-HQ/Garage.
- Native iOS app planned in `ios/` (see `ios/CLAUDE.md`).
- Every table has RLS by `user_id`. New tables need an owner policy in a migration under `supabase/`.
- The repo's schema has no explicit GRANT statements. Check table grants in the Supabase dashboard after creating a table. Don't assume.
- Next.js 16 has breaking changes. Read `AGENTS.md` and the bundled docs before writing web code.

## Features
- Digital owner's manuals, mileage-based maintenance schedule, monthly mileage tracker.

## Planned: native iOS
- Native Swift app with live OBD over Bluetooth LE (OBDLink CX, vLinker MC+ or Veepeak BLE). No WiFi adapters.
- CarPlay needs Apple's entitlement and the paid developer program. Build the phone gauges first.
- Reuse the existing vehicle and maintenance tables. Trip distance writes to `mileage_logs`.

## Note
Verified against the repo on 2026-11-15: table names, RLS, and storage paths match `supabase/schema.sql`. The earlier GRANT line was removed because the repo doesn't show it; confirm in Supabase before relying on it.

## Tweaks and design
- Tweak list: Claude Doc "Garage Tweaks" (https://claude.ai/artifact/H7KC76c17EGpK8D5WgPNX6). Never recreate it.
- Design canvas: "Garage Design" (https://claude.ai/artifact/3ZJBxuALy947Q1bvTKBu7W). Put UI mockups and other design work there, not in repo files.
- Add each requested change under its area heading as `[ ]` open.
- When you build something, mark it `[~]` and add a yellow note as its own paragraph directly below the item: bold yellow "Pending Test & Approval.", then what was built, the commit, what is untested. Never put notes in the tweak's own line. Only I mark things done (see Finished section below). Never mark `[x]` or move an item on your own.
- `[?]` is for decisions: mock options in Garage Design first and wait for my pick.
- Re-read the doc before every edit. Don't reword my items. Update the "Last updated · Tokens used · Check" line each edit.
- Full rules live in memory (garage-tweaks-doc-rules).
- After any edit to the Tweaks doc, read the whole doc and write it as plain Markdown to docs/tweaks-export.md. Keep the item keys ([ ], [~], [x], [?]), the section order, the Pending Test & Approval notes and the Finished section, and put the doc's Last updated line at the top. Commit it with the work. The doc stays the source of truth; the file is a read-only copy. Once a task is done, merge or push so the file reaches the default branch.

### Tweaks doc: Finished section (decided 2026-12-01)
- Keep the doc's existing area sections and order. One "Finished" section sits at the very bottom, below everything else, for features that are built and that I've approved.
- Built work stays in its own section, marked "Pending Test & Approval", until I confirm it.
- When I confirm an item (I say it works, or write "Looks good, clear it!" under it), move it from its section to Finished:
  - The line becomes `[x]`, starting with the section it came from, e.g. "Drive: rest timer".
  - Its yellow note says what was done, the date I confirmed it, the commits, and where the code lives.
  - Remove my "looks good" note.
  - Don't delete confirmed items yourself.
- Why: every night another agent reads what each Claude agent built and wrote that day, reviews it, and then clears Finished. Each Finished note must say enough for that review. Anything in Finished may be gone by morning, so never rely on it as the record: CLAUDE.md, the project's notes and git are the record.
- If the Claude Docs or artifact tools aren't available in this session, say so. Don't guess at the doc's contents.

## Watch Bill recap
End every reply that finishes a request with one last line that starts with "Recap:", then one or two plain sentences, under 35 words. Say what you did and where it stands now, using these words where they fit: built, mocked up, waiting on your decision, waiting on your test, not built. Then say what is left or what you need from the user. No commit IDs, markdown, links or code in that line. Keep your normal reply above it; the recap is extra, not a replacement.
Example: Recap: The Message traffic redesign is built and waiting on your test on the phone; the Watch Bill cards are mocked up in Agent Design and waiting on your pick.

## Compact Instructions
When compacting, keep: decisions and why, rules and preferences I stated, open items and anything waiting on me, the task in progress with files in flight, and failed attempts. Drop finished work already in git, anything already in CLAUDE.md or the Garage Tweaks doc, and long tool output.

## Token count
After each task, add only the new usage since the last update to "Tokens used" in the Garage Tweaks doc's update line. Weighted = input + 2 × cache write + 0.1 × cache read + 5 × output. Use `/cost` or `/usage` for the numbers, and say which basis you used.

@AGENTS.md
