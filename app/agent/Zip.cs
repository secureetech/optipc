using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;

namespace AgentVirtuel
{
    /// <summary>Contrôle un fichier zip pour de vrai : chaque fichier est relu et sa somme de contrôle comparée (.NET ne le fait pas).</summary>
    public static class Zip
    {
        static readonly uint[] T = Table();
        static uint[] Table() { var t = new uint[256]; for (uint i = 0; i < 256; i++) { uint c = i; for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1; t[i] = c; } return t; }

        /// <summary>« bon », « motdepasse » ou « abime ». Au-delà de limite octets relus, le reste n'est pas contrôlé.</summary>
        public static string Etat(string f, long limite)
        {
            try
            {
                List<uint> crc = new List<uint>(); bool cle = false;
                using (var s = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                {
                    int n = (int)Math.Min(s.Length, 65557); var b = new byte[n]; s.Seek(-n, SeekOrigin.End); Lire(s, b);
                    int p = n - 22; while (p >= 0 && !(b[p] == 0x50 && b[p + 1] == 0x4B && b[p + 2] == 5 && b[p + 3] == 6)) p--;
                    if (p < 0) return "abime";
                    long nb = b[p + 10] | b[p + 11] << 8, d = BitConverter.ToUInt32(b, p + 16);
                    if (nb == 0xFFFF || d == 0xFFFFFFFF) nb = -1;   // zip64 : pas de sommes à comparer
                    else
                    {
                        s.Seek(d, SeekOrigin.Begin); var h = new byte[46];
                        for (long i = 0; i < nb; i++)
                        {
                            Lire(s, h); if (h[0] != 0x50 || h[1] != 0x4B || h[2] != 1) { crc.Clear(); break; }
                            if ((h[8] & 1) != 0) cle = true; crc.Add(BitConverter.ToUInt32(h, 16));
                            s.Seek((h[28] | h[29] << 8) + (h[30] | h[31] << 8) + (h[32] | h[33] << 8), SeekOrigin.Current);
                        }
                    }
                }
                if (cle) return "motdepasse";
                using (var z = ZipFile.OpenRead(f))
                {
                    long lu = 0; var t = new byte[65536]; int i = 0;
                    foreach (var e in z.Entries)
                    {
                        uint c = 0xFFFFFFFF; using (var s = e.Open()) { int k; while ((k = s.Read(t, 0, t.Length)) > 0) { for (int j = 0; j < k; j++) c = T[(c ^ t[j]) & 255] ^ (c >> 8); lu += k; if (lu > limite) return "bon"; } }
                        if (crc.Count == z.Entries.Count && crc[i] != (c ^ 0xFFFFFFFF)) return "abime"; i++;
                    }
                }
                return "bon";
            }
            catch { return "abime"; }
        }
        static void Lire(Stream s, byte[] b) { int n = 0, k; while (n < b.Length && (k = s.Read(b, n, b.Length - n)) > 0) n += k; if (n < b.Length) throw new EndOfStreamException(); }
    }
}
