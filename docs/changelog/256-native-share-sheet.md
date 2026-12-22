# #256 Native share sheet for web debriefs

The web share button now offers the run PNG to the phone's share sheet when
the browser accepts that file. Unsupported browsers and failed requests
download the PNG. Cancelling the sheet leaves the player on the debrief
without a download. The export signal still reports the request immediately.
Desktop file output and card rendering are unchanged.

Verification covers Godot import, the GUT suite (including fallback decisions
and desktop PNG output), and a Node smoke test with mocked Web Share calls.
Phone testing remains open, particularly browser gesture and download policies.
Native iOS and Android share plugins are future work once those exports exist.
