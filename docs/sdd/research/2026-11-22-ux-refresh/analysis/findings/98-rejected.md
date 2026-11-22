# Rejected information — ux-refresh

Each findings file keeps its own "Rejected Information" table with the source and the condition to re-include. This
file groups them; nothing here is used by research.md.

| Group | Rows | Files | Why rejected |
| --- | --- | --- | --- |
| tado business and commercial material: savings claims, subscription prices, paywall lists and fee backlash | 3 | tado-official #1, #3; tado-reception #1 | Marketing or business model, not UI patterns |
| tado hardware and ecosystem: Heat Pump Optimizer, hydronic balancing, EV charging, Matter, radiator head design, generation compatibility | 3 | tado-official #2; tado-reception #2, #5 | Hardware or product line, not app UX |
| tado integrations, API limits, support quality | 2 | tado-reception #3, #4 | Out of scope (tado API excluded; support is not UX) |
| Cooling-specific tado control article | 1 | tado-official #4 | Cooling out of heating scope until M3 |
| Other products' dial write-ups and patents (Nest, Lyric) | 1 | tado-reception #6 | Used only as generic evidence that dials exist |
| Flutter items not relevant to an Android UI refresh: desktop/iOS windowing, Widget Previews, launcher dynamic colour, forum posts on Syncfusion eligibility | 4 | flutter-m3 #1-#4 | Platform or tooling outside the question; low-confidence forum content |
| Ostoja logic behind the UI: poll cadence, pending timeout, REST adapter, history store, clipboard clearing, sign-in host rules, meter totals, unrelated review notes | 9 | ostoja-ui #1-#9 | Data or security behaviour, not presentation |
| Ostoja test infrastructure not tied to UI: sanitiser, recorder, live suite, file store tests, Android night styles, sign-in pumping, server tests, real fixture captions | 8 | ostoja-tests #1-#8 | Not coupled to layout or text; captions forbidden to record |
| Supla items not tado-like: HVAC dryer/fan functions, `altIcon` variants, EM reactive power, SRPC details, chart licence comparison | 5 | feature-fit #1-#5 | Not tado-like features, or settled elsewhere (ADR-0008) |
