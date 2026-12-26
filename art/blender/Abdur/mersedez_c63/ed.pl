undef $/; $_=<STDIN>;
s/AvdiRS3_RIG_split/Suprema_RIG_split/g; s/AvdiRS3-v1rig-20261225/Suprema-R91-v1rig-20261226/; s/Avdi RS3/Toyoda Suprema/g; s/installed RS3/installed Suprema/; s/AvdiRS3/Suprema/g;
s/DoorDark = "Trim", DoorShell/DoorDark = "Trim", DoorInner = "Accents", HatchCarbon = "Carbon", DoorShell/;
s/(P\.RedLens = )/P.Carbon = { R(24, 25, 28), M.SmoothPlastic, 0, 0.16 }\n$1/;
s/meshes == 86, "expected 86/meshes == 87, "expected 87/;
s/ClusterDisplay = \{.*?\} \} do/ClusterDisplay = { Vector3.new(-1.448, 3.366, -1.727), Vector3.new(0, 0.158, 0.987), Vector3.new(0.86, 0.33, 0.01) }, CentreScreen = { Vector3.new(-0.04, 3.522, -0.793), Vector3.new(0, 0.215, 0.977), Vector3.new(0.9, 0.47, 0.01) } } do/s;
s/CFrame\.new\(0, 5\.125, 0\.6\)/CFrame.new(0, 5.1, 1.5)/; s/ Then the number plate\.//;
s/local out = Vector3.*?text\.Parent = face\n//s; print;
