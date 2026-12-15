# #95 Ordinary doors during pursuit

Closing a door now buys time without permanently stopping an awake enemy.
DoorBreaking searches in turns, charging an extra turn to break a closed door.
All chasing enemies use it, including carriers through BasicDemon. A break
leaves a passable, untoggleable frame. Room-bound actors still cannot leave.

Main redraws the placeholder frame and broadcasts a NoiseBus bubble with
radius 8 on break and 2 on free open/close. CombatConfig and Tunables expose
the values. Snapshot v2 stores an optional broken flag on open door rows.
The ASCII floor dump uses % for broken frames.

Headless import had no script errors. GUT passed 472/472 including chase,
sleep, weighted routing, repeated seed, noise, swarm wake and save tests.

Follow up on noise balance and device readability. The balance simulation
does not wire Main's noise effects. Boss-specific doors remain out of scope.
