# Performance audit, 2026-11-12 (Studio, 1 player, parked on the highway)

Measured with Heartbeat frame times over 5 s, in Studio play (desktop PC). Phones need a real-device check.

| Where | Avg frame | p95 | Max | Notes |
|---|---|---|---|---|
| Server, at menu | 16.7 ms | 18.1 ms | 21.4 ms | 44,249 parts (43,766 under Workspace.Nafis), streaming on |
| Server, driving spot, 34 traffic cars | 16.7 ms | 18.0 ms | 19.2 ms | 417 unanchored parts (cars) |
| Client, same | 16.7 ms | 19.0 ms | 21.1 ms | 657 streamed parts, 39 sounds in Workspace (27 playing), 4 in SoundService |

- 60 fps held everywhere; no spikes over 27 ms.
- Sound: 27 playing with 34 traffic cars nearby. That's within budget because AI engines only run within 220 studs, at most 2 start per frame, and other players are capped to the nearest 5 (new today).
- Parts: the world is big on the server (44k) but streaming keeps the client at about 650.
- Not measured: a full 12-player server, a phone, and a long run's memory growth. Do these on the next live test (RunRecorder + the Developer Console memory tab).
