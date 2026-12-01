# Recorded sound effects

A file here named after a sound replaces the sound synthesized in
`scripts/audio/sfx.gd`. A missing file keeps the synthesized sound, so sounds
can be replaced one at a time. The game looks for `.ogg`, then `.wav`, then
`.mp3`.

The recorded sounds come from [Ludo.ai](https://ludo.ai) (sound effects
generator), credited in `assets/CREDITS.md`.

## Adding or replacing a sound

1. Generate it in Ludo (it exports `.mp3`) and save it here.
2. Convert it to Ogg Vorbis before committing (keep only the `.ogg` in the
   repository; the original MP3s live outside it):
   - cut to the useful part and remove the silence at the start, so the sound
     plays right on the action; short fade-out at the end;
   - mono, 44.1 kHz, `libvorbis -q:a 5`;
   - peak normalized to -1 dBFS (the volume of each player is set in the game);
   - loops: cross-fade the last second into the first, so the end flows into
     the start without a click. They loop by themselves in the game.
3. Credit it in `assets/CREDITS.md`.

Example (one-shot):

```
ffmpeg -ss 0.68 -to 1.32 -i original.mp3 -ac 1 -ar 44100 \
  -af "silenceremove=start_periods=1:start_threshold=-50dB,afade=t=out:st=0.6:d=0.04,volume=3.8dB" \
  -c:a libvorbis -q:a 5 honk.ogg
```

**Tone:** the swan is clumsy and the game is for kids. Textures (sand, water,
thuds) can be realistic; the swan's own voice (honk, scream, losing jingle)
stays funny and cartoonish.

## Sounds

| File | Plays when | Now |
|---|---|---|
| `step_1` … `step_4` | each footstep (picked at random, pitch varied) | recorded (Ludo) |
| `jump` | the swan jumps | recorded (Ludo) |
| `land` | landing from a jump, and bumping into a log, rock or bush | recorded (Ludo) |
| `honk` | horn button (H, Y/Triangle) and the intro hatch | recorded (Ludo) |
| `scream` | falling into space (Sidereal Circuit) | recorded (Ludo) |
| `lose` | drowning | recorded (Ludo) |
| `pop` | drowning bubbles popping, intro egg | recorded (Ludo) |
| `bark` | dog in the bag (horn and now and then) | recorded (Ludo) |
| `meow` | cat in the bag (horn and now and then) | recorded (Ludo) |
| `start_beep` | red start lights ("tu") | recorded (Ludo) |
| `start_go` | green start light ("tuuuu") | recorded (Ludo) |
| `whistle` | crossing the finish line (about 2 s) | synthesized (the Ludo take was 0.3 s) |
| `waves` | sea on the Desert Island (loop, 8–10 s) | synthesized (the Ludo take was 0.5 s) |
| `crowd_cheer` | crowd roar at the Colosseum | recorded (Ludo) |
| `crowd_murmur` | crowd waiting at the Colosseum (loop) | recorded (Ludo) |
| `moo` | cows in the Swiss Alps | recorded (Ludo) |
| `temple_bell` | bell on the Great Wall | recorded (Ludo) |
