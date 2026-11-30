# Coupe V10 sound companion

`OrangeCoupeAudio.cs` supplies the Windows GUI entry point and `CoupeSound.cs` supplies the stereo mixer and the game-session audio interface. Both files compile into one 64-bit .NET Framework application. The application reads the six WAV files from the `Audio` folder beside its executable.

To build from this folder on Windows, run this command in a command prompt with the .NET Framework 4.x compiler installed.

```bat
"%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /out:OrangeCoupeAudio.exe OrangeCoupeAudio.cs CoupeSound.cs
```

The distributed executable was compiled with Mono C# compiler 6.12.0.199 for the same .NET Framework runtime using the x64 platform, C# 5, `-target:winexe` and `-optimize+`. Its SHA-256 is `69195313ccb9b0378df4d26fbe3db98580157a6699f778d21accf4e5c311a92f`.

The installed game starts the companion on entry into an orange coupe. It gives the companion the game process ID. The companion reads the current driver's telemetry, fades on exit or loss of focus, and closes when the game closes.
