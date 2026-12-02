# Polish Crossing Decor

A Minecraft Transport Simulator / Immersive Vehicles content pack adding Polish railway crossing decor, including gates and signals.
***
## <span style="color:#E03E2D;">This mod will no longer be updated!</span>
***
## Download

Polish Crossing Decor is available on:

* [CurseForge](https://www.curseforge.com/minecraft/mc-mods/polish-crossing-decor-iv)
* [Modrinth](https://modrinth.com/project/polish-crossing-decor-iv)

## Added decor

### Gates

* RHR-95

### Signals

* SD-K2
* EHZ-31

## Build workflow

This repository contains the pack-building script and source folders needed to generate the JAR packages for the supported Minecraft versions.

```powershell
# Validate without writing output
.\build-pack.ps1 -ValidateOnly

# Build all supported versions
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
├─ builds/
├─ README.md
├─ .gitignore
├─ .gitattributes
├─ LICENSE
└─ pack-builder.json
```

## License

This project is licensed under the GNU General Public License v3.0.
