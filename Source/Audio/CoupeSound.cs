using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

namespace GroundworkCoupe
{
    internal static class Native
    {
        [DllImport("kernel32.dll", SetLastError = true)]
        internal static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
        [DllImport("kernel32.dll")]
        internal static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
        [DllImport("kernel32.dll")]
        internal static extern bool CloseHandle(IntPtr handle);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        internal static extern IntPtr OpenFileMappingW(uint access, bool inherit, string name);
        [DllImport("kernel32.dll")]
        internal static extern IntPtr MapViewOfFile(IntPtr handle, uint access, uint high, uint low, UIntPtr length);
        [DllImport("kernel32.dll")]
        internal static extern bool UnmapViewOfFile(IntPtr address);
        [DllImport("user32.dll")]
        internal static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")]
        internal static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
        [DllImport("winmm.dll")]
        internal static extern uint waveOutOpen(out IntPtr handle, uint deviceId, ref WaveFormat format,
                                               IntPtr callback, IntPtr instance, uint flags);
        [DllImport("winmm.dll")]
        internal static extern uint waveOutPrepareHeader(IntPtr handle, IntPtr header, uint size);
        [DllImport("winmm.dll")]
        internal static extern uint waveOutUnprepareHeader(IntPtr handle, IntPtr header, uint size);
        [DllImport("winmm.dll")]
        internal static extern uint waveOutWrite(IntPtr handle, IntPtr header, uint size);
        [DllImport("winmm.dll")]
        internal static extern uint waveOutReset(IntPtr handle);
        [DllImport("winmm.dll")]
        internal static extern uint waveOutClose(IntPtr handle);
    }

    [StructLayout(LayoutKind.Sequential, Pack = 2)]
    internal struct WaveFormat
    {
        internal ushort Tag, Channels;
        internal uint SamplesPerSecond, AverageBytesPerSecond;
        internal ushort BlockAlign, BitsPerSample, ExtraSize;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct WaveHeader
    {
        internal IntPtr Data;
        internal uint BufferLength, BytesRecorded;
        internal IntPtr User;
        internal uint Flags, Loops;
        internal IntPtr Next, Reserved;
    }

    internal sealed class WaveOutput : IDisposable
    {
        const int FrameCount = 384;
        static readonly uint HeaderSize = (uint)Marshal.SizeOf(typeof(WaveHeader));
        static readonly int FlagsOffset = Marshal.OffsetOf(typeof(WaveHeader), "Flags").ToInt32();
        readonly short[] stereo = new short[FrameCount * 2];
        readonly Buffer[] queue = new Buffer[4];
        IntPtr handle;

        sealed class Buffer
        {
            internal IntPtr Header, Samples;
            internal bool Prepared, Written;
        }

        internal WaveOutput()
        {
            WaveFormat format = new WaveFormat();
            format.Tag = 1;
            format.Channels = 2;
            format.SamplesPerSecond = Mixer.Rate;
            format.BlockAlign = 4;
            format.BitsPerSample = 16;
            format.AverageBytesPerSecond = format.SamplesPerSecond * format.BlockAlign;
            try
            {
                Require(Native.waveOutOpen(out handle, uint.MaxValue, ref format,
                                           IntPtr.Zero, IntPtr.Zero, 0), "open the playback device");
                for (int i = 0; i < queue.Length; ++i)
                {
                    Buffer buffer = new Buffer();
                    queue[i] = buffer;
                    buffer.Samples = Marshal.AllocHGlobal(FrameCount * 4);
                    buffer.Header = Marshal.AllocHGlobal((int)HeaderSize);
                    WaveHeader header = new WaveHeader();
                    header.Data = buffer.Samples;
                    header.BufferLength = FrameCount * 4;
                    Marshal.StructureToPtr(header, buffer.Header, false);
                    Require(Native.waveOutPrepareHeader(handle, buffer.Header, HeaderSize),
                            "prepare a playback buffer");
                    buffer.Prepared = true;
                }
            }
            catch
            {
                Dispose();
                throw;
            }
        }

        // Requeue ready buffers in queue order, including after app delays
        // that leave more than one buffer complete at once.
        int next;

        internal void Pump(Mixer mixer)
        {
            for (int i = 0; i < queue.Length; ++i)
            {
                Buffer buffer = queue[next];
                if (buffer.Written && (Marshal.ReadInt32(buffer.Header, FlagsOffset) & 1) == 0)
                    return;
                mixer.Mix(stereo);
                Marshal.Copy(stereo, 0, buffer.Samples, stereo.Length);
                Require(Native.waveOutWrite(handle, buffer.Header, HeaderSize), "queue coupe audio");
                buffer.Written = true;
                next = (next + 1) % queue.Length;
            }
        }

        static void Require(uint status, string action)
        {
            if (status != 0)
                throw new InvalidOperationException("Couldn't " + action + " (Windows audio error " +
                                                    status.ToString(CultureInfo.InvariantCulture) + ").");
        }

        public void Dispose()
        {
            if (handle == IntPtr.Zero)
                return;
            Native.waveOutReset(handle);
            foreach (Buffer buffer in queue)
            {
                if (buffer == null)
                    continue;
                // Retain any memory Windows still owns if the device failed.
                if (buffer.Prepared && Native.waveOutUnprepareHeader(handle, buffer.Header, HeaderSize) != 0)
                    continue;
                if (buffer.Header != IntPtr.Zero)
                    Marshal.FreeHGlobal(buffer.Header);
                if (buffer.Samples != IntPtr.Zero)
                    Marshal.FreeHGlobal(buffer.Samples);
            }
            Native.waveOutClose(handle);
            handle = IntPtr.Zero;
        }
    }

    internal struct Snapshot
    {
        internal const uint Magic = 0x3156434f;
        internal const int Bytes = 64;
        internal int Occupied;
        internal uint Generation;
        internal long Timestamp, SimulationTick;
        internal float SpeedMps, Load;

        internal static bool Decode(byte[] bytes, int sequence, int pid, out Snapshot snapshot)
        {
            snapshot = new Snapshot();
            if (bytes.Length != Bytes || (sequence & 1) != 0 || sequence == 0 ||
                BitConverter.ToInt32(bytes, 0) != sequence || BitConverter.ToUInt32(bytes, 4) != Magic ||
                BitConverter.ToUInt32(bytes, 8) != 1 || BitConverter.ToInt32(bytes, 12) != pid)
                return false;
            snapshot.Timestamp = BitConverter.ToInt64(bytes, 16);
            snapshot.SimulationTick = BitConverter.ToInt64(bytes, 24);
            snapshot.Occupied = BitConverter.ToInt32(bytes, 32);
            snapshot.Generation = BitConverter.ToUInt32(bytes, 36);
            snapshot.SpeedMps = BitConverter.ToSingle(bytes, 40);
            snapshot.Load = BitConverter.ToSingle(bytes, 44);
            return snapshot.Timestamp > 0 && snapshot.Occupied >= 0 && snapshot.Occupied <= 1 &&
                   snapshot.SpeedMps >= -150 && snapshot.SpeedMps <= 150 &&
                   snapshot.Load >= 0 && snapshot.Load <= 1;
        }

        internal bool IsPlayable(long now, long frequency, bool focused)
        {
            return focused && Occupied == 1 && Generation > 0 && Timestamp <= now &&
                   now - Timestamp <= frequency * 35 / 100;
        }
    }

    internal sealed class PacketReader : IDisposable
    {
        readonly int pid;
        readonly string name;
        readonly byte[] packet = new byte[Snapshot.Bytes];
        IntPtr mapping, view;
        long nextConnectionAttempt;

        internal PacketReader(int gamePid)
        {
            pid = gamePid;
            name = @"Local\GroundworkOrangeCoupeAudioV1-" + pid.ToString(CultureInfo.InvariantCulture);
        }

        internal bool Read(long now, out Snapshot snapshot)
        {
            snapshot = new Snapshot();
            if (view == IntPtr.Zero)
            {
                if (now < nextConnectionAttempt)
                    return false;
                nextConnectionAttempt = now + Stopwatch.Frequency / 4;
                mapping = Native.OpenFileMappingW(4, false, name);
                if (mapping == IntPtr.Zero)
                    return false;
                view = Native.MapViewOfFile(mapping, 4, 0, 0, new UIntPtr(Snapshot.Bytes));
                if (view == IntPtr.Zero)
                {
                    Native.CloseHandle(mapping);
                    mapping = IntPtr.Zero;
                    return false;
                }
            }

            int before = Marshal.ReadInt32(view);
            if ((before & 1) != 0 || before == 0)
                return false;
            Thread.MemoryBarrier();
            Marshal.Copy(view, packet, 0, packet.Length);
            Thread.MemoryBarrier();
            if (before != Marshal.ReadInt32(view))
                return false;
            return Snapshot.Decode(packet, before, pid, out snapshot);
        }

        public void Dispose()
        {
            if (view != IntPtr.Zero)
                Native.UnmapViewOfFile(view);
            if (mapping != IntPtr.Zero)
                Native.CloseHandle(mapping);
            view = IntPtr.Zero;
            mapping = IntPtr.Zero;
        }
    }

    internal sealed class Voice
    {
        readonly short[] sample;
        readonly bool loop;
        double phase;

        internal Voice(string directory, string name, bool looping)
        {
            loop = looping;
            sample = Load(Path.Combine(directory, name + ".wav"));
            phase = loop ? 0 : sample.Length;
        }

        static short[] Load(string path)
        {
            using (BinaryReader reader = new BinaryReader(File.OpenRead(path)))
            {
                if (reader.ReadUInt32() != 0x46464952)
                    throw new InvalidDataException(path + ": expected RIFF WAV");
                reader.ReadUInt32();
                if (reader.ReadUInt32() != 0x45564157)
                    throw new InvalidDataException(path + ": expected WAVE");
                bool isPcm = false;
                while (reader.BaseStream.Length - reader.BaseStream.Position >= 8)
                {
                    uint chunk = reader.ReadUInt32();
                    uint size = reader.ReadUInt32();
                    long end = reader.BaseStream.Position + size;
                    if (end > reader.BaseStream.Length)
                        break;
                    if (chunk == 0x20746d66 && size >= 16)
                    {
                        isPcm = reader.ReadUInt16() == 1 && reader.ReadUInt16() == 1 &&
                                reader.ReadUInt32() == Mixer.Rate && reader.ReadUInt32() == 2 * Mixer.Rate &&
                                reader.ReadUInt16() == 2 && reader.ReadUInt16() == 16;
                    }
                    if (chunk == 0x61746164 && isPcm && size > 4 && size % 2 == 0 && size < 8 * 1024 * 1024)
                    {
                        short[] output = new short[size / 2];
                        for (int i = 0; i < output.Length; ++i)
                            output[i] = reader.ReadInt16();
                        return output;
                    }
                    reader.BaseStream.Position = end + (size & 1);
                }
            }
            throw new InvalidDataException(path + ": expected mono 16-bit PCM at 44.1 kHz");
        }

        internal void Trigger()
        {
            phase = 0;
        }

        internal void Stop()
        {
            if (!loop)
                phase = sample.Length;
        }

        internal float Step(double pitch)
        {
            if (phase >= sample.Length)
                return 0;
            int i = (int)phase;
            int following = i + 1 == sample.Length ? (loop ? 0 : i) : i + 1;
            double value = sample[i] + (phase - i) * (sample[following] - sample[i]);
            phase += pitch;
            if (loop && phase >= sample.Length)
                phase -= sample.Length;
            return (float)(value / 32768);
        }
    }

    internal sealed class Mixer
    {
        internal const int Rate = 44100;
        readonly double gain;
        readonly Voice idle, medium, high, starter, shift, tire;
        static readonly double[] Ratios = { 105, 75, 59, 48, 40, 35 };
        uint generation;
        int gear;
        double throttle, throttleTarget, driveSpeed, driveTarget, starterTime, shiftTime, volume, wantedVolume;
        internal double Rpm { get; private set; }
        internal int Gear { get { return gear + 1; } }

        internal Mixer(string assets, double outputGain)
        {
            gain = Math.Max(0, Math.Min(1, outputGain));
            idle = new Voice(assets, "engine_idle", true);
            medium = new Voice(assets, "engine_mid", true);
            high = new Voice(assets, "engine_high", true);
            starter = new Voice(assets, "engine_start", false);
            shift = new Voice(assets, "gear_shift", false);
            tire = new Voice(assets, "tire_roll", true);
            Rpm = 900;
        }

        internal void Select(Snapshot packet, bool active)
        {
            wantedVolume = active ? gain : 0;
            if (!active)
                return;
            if (generation != packet.Generation)
            {
                generation = packet.Generation;
                Rpm = 900;
                gear = 0;
                starterTime = 0.60;
                shiftTime = 0;
                starter.Trigger();
                shift.Stop();
            }
            driveTarget = packet.SpeedMps * 3.6;
            throttleTarget = packet.Load;
        }

        internal void Mix(short[] output)
        {
            double seconds = output.Length / 2.0 / Rate;
            driveSpeed += (driveTarget - driveSpeed) * Math.Min(1, seconds * 12);
            throttle += (throttleTarget - throttle) * Math.Min(1, seconds * 8);
            double speed = Math.Abs(driveSpeed);
            bool reversing = driveSpeed < -1;
            double rpmFromSpeed = speed * (reversing ? 110 : Ratios[gear]);
            double shiftUp = 3900 + 4100 * throttle;
            bool shiftNow = false;
            if (wantedVolume > 0 && shiftTime <= 0 && !reversing)
            {
                if (gear < Ratios.Length - 1 && rpmFromSpeed > shiftUp)
                {
                    ++gear;
                    shiftNow = true;
                }
                else if (gear > 0 && rpmFromSpeed < 1500 + 1400 * throttle &&
                         speed * Ratios[gear - 1] < shiftUp - 600)
                {
                    --gear;
                    shiftNow = true;
                }
            }
            if (shiftNow)
            {
                shiftTime = 0.32;
                shift.Trigger();
                rpmFromSpeed = speed * Ratios[gear];
            }
            shiftTime = Math.Max(0, shiftTime - seconds);
            starterTime = Math.Max(0, starterTime - seconds);
            double desiredRpm = Math.Min(8500, Math.Max(900 + 1950 * throttle, rpmFromSpeed));
            Rpm += (desiredRpm - Rpm) * Math.Min(1, seconds * (shiftNow ? 15 : 8));
            double mixMid = Math.Max(0, Math.Min(1, Math.Log(Rpm / 900) / Math.Log(3500.0 / 900)));
            double mixHi = Math.Max(0, Math.Min(1, Math.Log(Rpm / 3500) / Math.Log(6800.0 / 3500)));
            double idleWeight = Math.Cos(mixMid * Math.PI / 2);
            double midWeight = Math.Sin(mixMid * Math.PI / 2) * Math.Cos(mixHi * Math.PI / 2);
            double highWeight = Math.Sin(mixHi * Math.PI / 2);
            double engineEnergy = (0.29 + throttle * 0.46) * (1 - Math.Min(0.72, starterTime));
            if (shiftTime > 0.19)
                engineEnergy *= 0.71;
            double tireMix = Math.Min(0.16, speed * 0.003);
            for (int i = 0; i < output.Length; i += 2)
            {
                volume += (wantedVolume - volume) * (wantedVolume == 0 ? 0.008 : 0.0018);
                if (wantedVolume == 0 && volume < 0.000025)
                    volume = 0;
                double waves = idleWeight * idle.Step(Rpm / 900) +
                               midWeight * medium.Step(Rpm / 3500) +
                               highWeight * high.Step(Rpm / 6800);
                double sound = volume * (waves * engineEnergy + starter.Step(1) * 0.59 +
                                         shift.Step(1) * 0.36 +
                                         tire.Step(0.82 + Math.Min(0.82, speed * 0.01)) * tireMix);
                short value = (short)Math.Round(Math.Max(-1, Math.Min(1, sound)) * 32767);
                output[i] = value;
                output[i + 1] = value;
            }
        }
    }

    public static class Companion
    {
        public static void Run(int pid, string assetFolder, double gain, string traceFile)
        {
            const uint Synchronize = 0x00100000, WaitTimeout = 258;
            IntPtr game = Native.OpenProcess(Synchronize, false, pid);
            if (game == IntPtr.Zero)
                throw new InvalidOperationException("The selected Groundwork preview has already closed.");
            try
            {
                Mixer mixer = new Mixer(assetFolder, gain);
                using (PacketReader reader = new PacketReader(pid))
                using (StreamWriter trace = String.IsNullOrEmpty(traceFile) ? null : new StreamWriter(traceFile, false))
                {
                    WaveOutput audio = null;
                    Snapshot latest = new Snapshot();
                    bool? previousActive = null;
                    long lastTrace = 0;
                    try
                    {
                        if (trace != null)
                            trace.WriteLine("qpc,simulation_tick,occupied,focused,playing,generation,speed_mps,load,rpm,gear");
                        while (Native.WaitForSingleObject(game, 0) == WaitTimeout)
                        {
                            uint foregroundPid;
                            Native.GetWindowThreadProcessId(Native.GetForegroundWindow(), out foregroundPid);
                            bool focused = foregroundPid == (uint)pid;
                            long now = Stopwatch.GetTimestamp();
                            Snapshot packet;
                            if (reader.Read(now, out packet))
                                latest = packet;
                            bool active = latest.IsPlayable(now, Stopwatch.Frequency, focused);
                            mixer.Select(latest, active);
                            if (active && audio == null)
                                audio = new WaveOutput();
                            if (audio != null)
                                audio.Pump(mixer);
                            if (trace != null && (active != previousActive || now - lastTrace > Stopwatch.Frequency / 4))
                            {
                                trace.WriteLine(String.Format(CultureInfo.InvariantCulture,
                                    "{0},{1},{2},{3},{4},{5},{6:F2},{7:F3},{8:F0},{9}",
                                    now, latest.SimulationTick, latest.Occupied, focused ? 1 : 0, active ? 1 : 0,
                                    latest.Generation, latest.SpeedMps, latest.Load, mixer.Rpm, mixer.Gear));
                                trace.Flush();
                                lastTrace = now;
                            }
                            previousActive = active;
                            Thread.Sleep(5);
                        }
                    }
                    finally
                    {
                        if (audio != null)
                            audio.Dispose();
                    }
                }
            }
            finally
            {
                Native.CloseHandle(game);
            }
        }
    }
}
