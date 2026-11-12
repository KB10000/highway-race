# Design: getting in and out of the car (overnight plan A16)

Nafis asked for this: the avatar walks up to the car, opens the door, sits, and gets out on a key.

## Today
- Server/PlayerCars builds the car, scales the avatar to fit the seat, and keeps them seated with
  `seat:Sit(humanoid)`. Jump is used for the car's hop (Nafis_Jump), so the default
  "jump to leave a seat" path is effectively dead.
- CarController starts on the humanoid's Seated event. Many systems assume a seated driver:
  RunRecorder, scoring, police, the turret, and the CarCamera.

## Plan (smallest working version first)
1. **Exit key (F / phone EXIT button)** only while the car is slower than 5 mph.
   - The client fires Nafis_CarDoor("Exit"). The server checks the car is the player's own, the
     speed is low, the player isn't wanted (stars = 0, so you can't bail out of a chase), and the
     car isn't wrecked.
   - The server stands the avatar up next to the driver door: CFrame = seat CFrame * (-(width/2 + 2), 0, 0),
     with the avatar's scale restored to 1.
   - The car stays parked (anchored body, Contract.Attributes.Speed = 0). It keeps an
     OwnerUserId, and the "Parked" attribute is set.
   - CarController / CarCamera stop on unseat (they already react to Seated = false; check that
     CarCamera hands back to the Custom camera).
2. **Enter (E within 8 studs of your own parked car)**.
   - The client fires Nafis_CarDoor("Enter"). The server checks distance and ownership, unanchors
     the car, clears Parked, and runs the same scale-and-sit routine as spawning (the rescale()
     helper above).
   - A ProximityPrompt on the driver door shows "Get in" for the owner only (the prompt is created
     on the client, so others never see it).
3. **Door animation**: a "DoorL" part in each Blender body (cars.py extras) on a hinge.
   The client tweens it open (0.3 s), sits, then tweens it closed. Until the models have doors, skip it.
4. **Walking-around world**: safe zones, the tuning shop and the gas-station lobbies (A17) are
   where walking matters. The highway shoulder is not safe on foot: traffic hitting a walking
   player ragdolls them, and they respawn at their car.

## Risks / checks
- Every system that reads Contract.GetPlayerCar(player) must cope with a parked, empty car
  (police chases end on exit, Scoring pauses, RunRecorder logs EXIT / ENTER).
- Anti-exploit: Enter/Exit are rate-limited (0.5 s); server-side checks only. No client
  teleport is trusted.
- Gunner seat: the friends-only rule already lives in Server/PlayerCars.
- Test: exit, walk 10 studs, enter, drive. Exit while moving is refused. Exit while wanted is
  refused. A respawn while parked gives a fresh car.
