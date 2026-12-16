# Elite patrol after investigating noise (#149)

Elites stay awake after reaching a noise or failing to advance. They patrol
within two cardinal steps of the noise, preferring forward, right, left,
then back. Seeing the knight resumes combat. Hearing another noise redirects
the investigation.

Mid-floor saves retain the noise cell and a patrol flag. Older saves default
to no patrol. The saved facing determines the next step without consuming RNG.

An elite with no legal neighbor in range waits awake, including when a
blockage leaves it far from the noise.

Verification covers headless import, the script error scan and GUT tests for
movement, replay, blocked cells, melee, new noise and save restoration.
