# Retry Pages deployment after an upload (#76)

GitHub Pages can briefly miss a newly uploaded artifact. The web-build job now
reuses the single upload and retries failed deployments after 5, 20 and 60
seconds. The environment link uses the successful attempt's URL. A fourth
failure fails the job.

Godot import was clean and all 259 GUT tests passed. A local step simulation
covered success on each attempt and four failures. Any deploy error can trigger
the waits, adding up to 85 seconds plus deployment time for persistent errors.

After merge, check three consecutive main deployments, including closely spaced
merges if possible. Record run links, any retries and whether the play link
serves the latest build. Remove the workaround when deploy-pages retries lookup.
