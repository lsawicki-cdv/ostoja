# Manual check — cloud-schedules (T14)

The real-account check of design §5.8. Turning a schedule on and off are writes that the live suite never sends, and
the disable PUT's round trip has been checked only against the fake cloud. Write nothing in this file that identifies
the account: no captions, ids, host or e-mail.

## Instructions

Before starting:

- Build and run the app from branch `cloud-schedules` on a phone or the `ostoja_api34` emulator, for example
  `cd apps/mobile && flutter run`.
- Sign in with a ten-scope token. E-mail sign-in mints one, or paste a token made in the web UI with the ten scopes.

Steps:

1. **Make the test schedule in the Supla Cloud web UI.** It must be **off**, and its target must be one whose action
   is harmless, such as a spare light or dimmer. Never use the safe shutter, or a gate, lock, valve or cover a person
   relies on. Give it:
   - a caption, an end date (`dateEnd`), and retry turned off;
   - two entries in its config, one of them an action with a parameter, such as a brightness or percentage;
   - run times outside the next half hour, so it does not act during the check.

   Note the settings: the caption, times, actions with their parameters, start and end dates, and retry.
2. **Turn it on and off in the app.**
   1. Open the Schedules tab and find the schedule under its target.
   2. Turn its switch on and confirm in the dialog.
   3. Check that the card shows it on, with a next run.
   4. Turn the switch off. No dialog appears, and the card shows "Off".
3. **Compare in the web UI.** Reload the schedule. It should be off, with the caption, times, actions, parameters,
   dates and retry all unchanged from step 1.
4. **Delete the test schedule** in the web UI, so nothing is left on.

A difference in step 2 or step 3 is a defect: stop and report it, and do not change the code here.

## Result

- Date: 2026-12-09
- Result: pass. The schedule turned on with a next run and then off in the app, and the web UI showed it off with
  every setting unchanged.
- Target kind: a channel, a roller shutter.
- What differed: nothing.
- Test schedule deleted: yes.
- Departure from §5.8: the engineer used the live safe shutter as the target, which step 1 rules out. Its run times
  were outside the check, so the schedule did not act, and it was deleted afterwards. The live suite's rule (only
  `STOP` to the safe shutter) is unaffected, because the app turned the schedule on and off and sent no channel
  action.
