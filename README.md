# Mob

A small first-person strategy game. Lead a mob of up to 80 people on a new island every time, keep your fire lit, and beat the four red camps.

![Your mob storming the red fort at night, under the northern lights](images/fort.jpg)

## Download

**[Mac](https://github.com/mvdokh/mob/releases/latest/download/Mob-mac.zip)** · **[Windows](https://github.com/mvdokh/mob/releases/latest/download/Mob-windows.zip)** · **[Linux](https://github.com/mvdokh/mob/releases/latest/download/Mob-linux.zip)**

Unzip it and open Mob. The apps aren't signed, so your computer will ask about it the first time:

- **Mac:** try to open it once, then go to System Settings > Privacy & Security and choose **Open Anyway**.
- **Windows:** choose **More info**, then **Run anyway**.

Only the Mac version has been tested, on an Apple M4. If the Windows or Linux one breaks, please [open an issue](https://github.com/mvdokh/mob/issues).

## How to play

1. Press `E` to add people. They farm, build, pick up spears and defend home by themselves.
2. Look at a place and right-click to send someone there. Lighting cold fires makes room for more people.
3. Search houses, upstairs too, for tools, guns and supplies. There's a jetpack in one close to home.
4. Press `M` for the map. It shows how many fighters each red camp takes, and clicking one of your fires takes you there.
5. When you have enough fighters, right-click a camp's fire and go with them.
6. Keep some fighters near home. Raids bring archers, brutes and thieves, and red comes back for fires you take.

A game takes roughly 15 to 30 minutes and saves itself as you go. There's a short tutorial, and three difficulty levels.

| | | |
|---|---|---|
| ![People farming around the village fire at sunset](images/village.jpg) | ![Inside a barn with something to take](images/house.jpg) | ![The island map, dark where nobody has been](images/map.jpg) |

## Controls

| Key | Action |
|---|---|
| `W` `A` `S` `D`, `Shift`, mouse | Move, run, look |
| `Space` | Jump. With the jetpack, hold it to fly |
| Left click | Hit, shoot, take, light a fire |
| Right click | Send people, or attack |
| `1` to `9`, `0`, `-`, mouse wheel | Switch what you're holding |
| `E` | Add people |
| `Q` / `G` | Pick your whole mob / your fighters |
| `F` / `R` | Follow me / back to work |
| `M` | Map and travel |
| `Z` | Spyglass |
| `N` | Mute |
| `Esc` | Pause and settings |

## Run it from the source

Install [Godot 4.8](https://godotengine.org/download), then run `godot --path .` in this folder. `bash tests/run.sh` runs the tests, and `bash tools/build.sh` builds the downloads.
