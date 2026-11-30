using System;
using System.Globalization;
using System.IO;

namespace GroundworkCoupe
{
    internal static class OrangeCoupeAudio
    {
        private static int Main(string[] args)
        {
            int pid;
            if (args.Length != 1 ||
                !Int32.TryParse(args[0], NumberStyles.None, CultureInfo.InvariantCulture, out pid) ||
                pid <= 0)
                return 2;

            try
            {
                string assets = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Audio");
                Companion.Run(pid, assets, 0.55, null);
                return 0;
            }
            catch (Exception)
            {
                // Playback is independent of the game. A new entry into the
                // coupe can retry after a device is connected or reconfigured.
                return 1;
            }
        }
    }
}
