# AgriSense LK - Final manual acceptance tests

Build: ________________________  Date: ________________________
Device / emulator: ________________________
Tester: ________________________

Use fictional test accounts and plots. Write PASS only after observing the expected result, FAIL with the problem, or NOT RUN. Record screenshot filenames beside the corresponding test. For AI classifications, a correct response format does not by itself prove that the diagnosis is correct.

| ID | Test steps | Expected result | Actual / PASS/FAIL/NOT RUN | Evidence |
|---|---|---|---|---|
| UI01 | Start installed app | Splash, branded home or sign-in without crash | | |
| AUTH01 | Register a new fictional farmer | New farmer login, not officer access | | |
| AUTH02 | Sign out; enter wrong password; then correct password | Wrong rejected; correct login works | | |
| AUTH03 | Sign in existing test officer | Officer dashboard only | | |
| SC01 | Choose Tomato; upload a labelled leaf photo; analyze | Real model response, matching crop, score and guidance | | |
| SC02 | Repeat for Potato | Real Potato model response | | |
| SC03 | Repeat for Rice | Real Rice model response | | |
| SC04 | Repeat for Chilli | Real Chilli model response | | |
| SC05 | Choose gallery; cancel; try emulator camera | Cancel is safe; camera preview works if emulator supports camera | | |
| SC06 | Turn demo mode on and run sample; turn it off afterwards | Sample explicitly marked demo, real mode restored | | |
| SC07 | Try an invalid or unsupported photo | Invalid input rejected or uncertain result handled; record observed behavior, not guaranteed detection | | |
| LANG01 | Switch Sinhala and English | Translated supported UI and guidance; visible text remains usable | | |
| W01 | Choose district, refresh weather | Correct district, temperature/humidity/rain and 3-day forecast | | |
| W02 | Check moisture-risk rule against displayed readings | Elevated if humidity >=80% or precipitation >0; otherwise lower | | |
| FARM01 | Add crop with plot and planting date | Crop appears and database sync succeeds | | |
| FARM02 | Add today's calendar task, mark complete | Task state persists and sync succeeds | | |
| HIST01 | Save a real scan; add follow-up note | History and note saved to PostgreSQL | | |
| SYNC01 | Sign out/in with same account | Saved crop, task and history restored | | |
| SYNC02 | Sign in a different farmer | First farmer's data is not visible | | |
| OFF01 | Sign in as officer; refresh dashboard | Real counts and trends for logged account predictions | | |
| OFF02 | Publish fictional bilingual guidance; login as farmer and refresh | Farmer sees changed guidance | | |
| N01 | Create incomplete task due today; open notification bell | Calendar alert appears; Open navigates to My farm | | |
| N02 | Complete that task; reopen inbox | Completed activity's reminder disappears | | |
| N03 | Refresh weather and inbox | Alert only when actual same-district reading meets rule | | |
| N04 | Publish distinct officer guidance; refresh farmer inbox | Changed guidance appears unread | | |
| N05 | Save real non-healthy or uncertain prediction without note | Follow-up reminder appears; healthy/demo excluded | | |
| N06 | Save observation note | Follow-up reminder disappears | | |
| N07 | Mark all active alerts read, restart, login same farmer | Read state retained on device for that account | | |
| ERR01 | Temporarily disconnect emulator network; refresh; reconnect | Clear error or pending state; normal operation recovers | | |
| ERR02 | Add/cancel dialogs and change navigation repeatedly | No red assertion screen; usable navigation | | |
| APK01 | Install new debug APK over existing installation | Existing account-linked data still present | | |

## Independent model observations

For each photo record the ground-truth label (confirmed by a reliable label source or agriculture expert), predicted label, confidence, whether deferred, and whether correct. Do not use training images as independent evidence. Field testing with a small sample is preliminary; describe the number and distribution of photos, conditions, and limitations. Do not include private people, account passwords, login tokens or identifying farm addresses in screenshots.

## Final sign-off

- [ ] All planned tests either passed, or each failure/not-run item is documented.
- [ ] Measured metrics files retained for all trained models.
- [ ] Independent field evaluation limitations recorded.
- [ ] Working APK retained.
- [ ] No secrets in evidence files.
