# Coupe V10 sound companion

`OrangeCoupeAudio.cs` supplies the Windows GUI entry point and `CoupeSound.cs` supplies the stereo mixer and the game-session audio interface. Both files compile into one 64-bit .NET Framework application. The application reads `engine_start.wav`, `gear_shift.wav` and `tire_roll.wav` from the `Audio` folder beside its executable.

To build from this folder on Windows, run this command in a command prompt with the .NET Framework 4.x compiler installed.

```bat
"%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /out:OrangeCoupeAudio.exe OrangeCoupeAudio.cs CoupeSound.cs
```

The distributed executable was compiled with Roslyn 4.9 in C# 5 mode against the .NET Framework 4.5 reference assemblies. The build targets Windows GUI x64 with optimization and deterministic output. Its SHA-256 is `06c75cefe0b45efb13d2376d73770f4dfc17ae73443bd27c56a2d59234668e0e`.

The installed game starts the companion on entry into an orange coupe and gives it the game process ID. The game hook publishes real pickup chassis speed and filtered throttle. The mixer derives an RPM and gear schedule from both values. It synthesizes ten firings over two crankshaft revolutions and varies their strength slightly at each firing. The running engine phase continues across gear changes and audio buffers, with throttle and RPM shaping the tone. The startup and shift sounds play on their corresponding events.

The companion refills an eight-buffer queue when the audio device signals completion. It ramps pitch, tone and gain across each buffer, fades on exit or loss of focus, and closes with the game. Brief interruptions in telemetry or focus preserve playback. A confirmed seat exit rearms the starter.

`smooth_engine_audio.py` can reproduce the WAV assets from the original synthesized sounds. The starter and gear-change clips are low-pass filtered and begin and end at silence. Run these commands from the repository root with Python and NumPy installed.

```sh
mkdir -p audio-original
git archive v0.1.2 Sound/Audio | tar -x -C audio-original
python3 Source/Audio/smooth_engine_audio.py audio-original/Sound/Audio audio-smoothed
```
