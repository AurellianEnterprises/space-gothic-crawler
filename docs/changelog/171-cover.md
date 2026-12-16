# Room cover (#171)

From floor 3, spacious combat rooms can contain a solid pillar or crate so the knight and enemies can break sight and firing lanes. A separate seeded stream picks a diagonal position and visual variant. The center lines between doors remain clear.

Generation marks cover as walls before spawn, chest and hazard placement. FloorView draws placeholder art. Mid-floor snapshots record whether to regenerate cover so older saves retain their original terrain.

The headless import and script scan passed. All 594 GUT tests passed, including seeded placement, connectivity, movement, sight, shots and reload checks.

Some seeds have no eligible rooms. Check cover frequency and placeholder readability on device.
