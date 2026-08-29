# Polish Crossing Decor

<<<<<<< HEAD
A Minecraft Transport Simulator / Immersive Vehicles content pack adding Polish railway crossing decor.

## Added decor

### Gates
- RHR-95
- EEG-1
=======
A Minecraft Transport Simulator / Immersive Vehicles content pack adding Polish railway crossing decor, including gates and signals.

## Included decor

### Gates
- RHR-95
- EEG-1 (planned)
>>>>>>> 89e9c07 (secondary repo setup)

### Signals
- SD-K2
- EHZ-77 (planned)

<<<<<<< HEAD
## Included examples

### Gates
RHR-95:
![rhr-95_2m_lewo](https://github.com/gutekjj/polishcrossingdecor/blob/main/images/rhr-95_2m_lewo.png?raw=true "rhr-95_2m_lewo")

### Signals
SD-K2:
![sd-k2_with_bell_single_track](https://github.com/gutekjj/polishcrossingdecor/blob/main/images/sd-k2_with_bell_single_track.png?raw=true "sd-k2_with_bell_single_track")

## Supported versions

=======
## Supported versions

>>>>>>> 89e9c07 (secondary repo setup)
- 1.12.2
- 1.16.5
- 1.21.1

## Build workflow

<<<<<<< HEAD
This repository also contains the pack-building workspace used to generate the JAR packages for the supported Minecraft versions.
=======
This workspace contains the pack-building script and source folders needed to generate the JAR packages.
>>>>>>> 89e9c07 (secondary repo setup)

```powershell
# Validate without writing output
.\build-pack.ps1 -ValidateOnly

<<<<<<< HEAD
# Build all supported versions
=======
# Build all supported pack versions
>>>>>>> 89e9c07 (secondary repo setup)
.\build-pack.ps1

# Build one target version
.\build-pack.ps1 -Version 1.21.1
```

Built output is written to the `builds/` folder.

## Repo layout

```text
.
├─ build-pack.ps1
├─ build-pack.json
├─ input/
├─ old/
├─ builds/
├─ README.md
├─ .gitignore
├─ .gitattributes
<<<<<<< HEAD
├─ LICENSE
└─ pack-builder.json
```

## References

- https://github.com/DonBruce64/MinecraftTransportSimulator/wiki/Pack-Making-General-File-Structure
- https://github.com/DonBruce64/MinecraftTransportSimulator/wiki/Pack-Compiling-for-1.16.5
- https://github.com/DonBruce64/MinecraftTransportSimulator/wiki/Porting-Packs-to-1.21.1

=======
└─ LICENSE
```

>>>>>>> 89e9c07 (secondary repo setup)
## License

This project is licensed under the GNU General Public License v3.0.
