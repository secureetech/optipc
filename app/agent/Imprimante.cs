using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;

namespace AgentVirtuel
{
    /// <summary>Demande à l'imprimante elle-même comment elle va : SNMP d'abord, puis IPP. Lecture seule.</summary>
    public static class Imprimante
    {
        // ── SNMP v1 ──
        static byte[] Bloc(byte type, params byte[][] morceaux)
        {
            var m = new MemoryStream(); foreach (var x in morceaux) m.Write(x, 0, x.Length);
            var d = m.ToArray(); var r = new MemoryStream(); r.WriteByte(type);
            if (d.Length < 128) r.WriteByte((byte)d.Length); else if (d.Length < 256) { r.WriteByte(0x81); r.WriteByte((byte)d.Length); } else { r.WriteByte(0x82); r.WriteByte((byte)(d.Length >> 8)); r.WriteByte((byte)d.Length); }
            r.Write(d, 0, d.Length); return r.ToArray();
        }
        static byte[] Oid(string o)
        {
            var p = o.Split('.'); var r = new List<byte> { (byte)(int.Parse(p[0]) * 40 + int.Parse(p[1])) };
            for (int i = 2; i < p.Length; i++)
            {
                uint v = uint.Parse(p[i]); var t = new List<byte> { (byte)(v & 0x7f) };
                while ((v >>= 7) != 0) t.Insert(0, (byte)(v & 0x7f | 0x80));
                r.AddRange(t);
            }
            return r.ToArray();
        }
        static string LireOid(byte[] b, int d, int l)
        {
            var s = new StringBuilder(b[d] / 40 + "." + b[d] % 40); uint v = 0;
            for (int i = d + 1; i < d + l; i++) { v = v << 7 | (uint)(b[i] & 0x7f); if ((b[i] & 0x80) == 0) { s.Append('.').Append(v); v = 0; } }
            return s.ToString();
        }
        // Avance dans la réponse : rend le type, et place d au début des données et l à leur longueur.
        static int Tete(byte[] b, ref int p, out int l)
        {
            int t = b[p++]; l = b[p++];
            if ((l & 0x80) != 0) { int n = l & 0x7f; l = 0; while (n-- > 0) l = l << 8 | b[p++]; }
            if (l < 0 || p + l > b.Length) throw new InvalidDataException();
            return t;
        }
        /// <summary>Rend { oid, valeur } ; la valeur est un int, un byte[] ou un string (oid). null si pas de réponse.</summary>
        static object[] Snmp(UdpClient u, string oid, bool suivant)
        {
            var q = Bloc(0x30, new byte[] { 2, 1, 0 }, Bloc(4, Encoding.ASCII.GetBytes("public")),
                Bloc((byte)(suivant ? 0xA1 : 0xA0), new byte[] { 2, 1, 1, 2, 1, 0, 2, 1, 0 }, Bloc(0x30, Bloc(0x30, Bloc(6, Oid(oid)), new byte[] { 5, 0 }))));
            for (int essai = 0; essai < 2; essai++)
            {
                try
                {
                    u.Send(q, q.Length); var ep = new IPEndPoint(IPAddress.Any, 0); var b = u.Receive(ref ep);
                    int p = 0, l; Tete(b, ref p, out l); Tete(b, ref p, out l); p += l; Tete(b, ref p, out l); p += l; Tete(b, ref p, out l);
                    Tete(b, ref p, out l); p += l; Tete(b, ref p, out l); int err = l > 0 ? b[p] : 0; p += l; Tete(b, ref p, out l); p += l; if (err != 0) return null;
                    Tete(b, ref p, out l); Tete(b, ref p, out l); Tete(b, ref p, out l); var o = LireOid(b, p, l); p += l;
                    int t = Tete(b, ref p, out l);
                    if (t == 2 || t == 0x41 || t == 0x42 || t == 0x43) { int v = l > 0 && (b[p] & 0x80) != 0 && t == 2 ? -1 : 0; for (int i = 0; i < l; i++) v = v << 8 | b[p + i]; return new object[] { o, v }; }
                    var d = new byte[l]; Array.Copy(b, p, d, 0, l); return new object[] { o, d };
                }
                catch (SocketException) { }
                catch { return null; }
            }
            return null;
        }
        static Dictionary<string, object> Colonne(UdpClient u, string racine)
        {
            var r = new Dictionary<string, object>(); var o = racine;
            for (int i = 0; i < 20; i++) { var x = Snmp(u, o, true); if (x == null || !((string)x[0]).StartsWith(racine + ".")) break; o = (string)x[0]; r[o.Substring(racine.Length + 1)] = x[1]; }
            return r;
        }
        static string Texte(object o)
        {
            var b = o as byte[]; if (b == null) return "";
            string s; try { s = new UTF8Encoding(false, true).GetString(b); } catch { s = Encoding.GetEncoding(1252).GetString(b); }
            var r = new StringBuilder(); foreach (var c in s) if (c >= ' ') r.Append(c); return r.ToString().Trim();
        }

        /// <summary>Ce que l'imprimante dit d'elle-même. Clés : modele, papier, bourrage, capot, encre (vides), niveaux, autre, source. null si elle ne répond pas.</summary>
        public static Dictionary<string, object> Etat(string ip)
        {
            return ParSnmp(ip) ?? ParIpp(ip, "/ipp/print") ?? ParIpp(ip, "/ipp/printer");
        }
        static Dictionary<string, object> Vide(string source) { return new Dictionary<string, object> { { "modele", "" }, { "papier", false }, { "bourrage", false }, { "capot", false }, { "encre", new List<string>() }, { "niveaux", new List<string>() }, { "autre", "" }, { "source", source } }; }

        static Dictionary<string, object> ParSnmp(string ip)
        {
            try
            {
                using (var u = new UdpClient())
                {
                    u.Client.ReceiveTimeout = 900; u.Connect(ip, 161);
                    var e = Snmp(u, "1.3.6.1.2.1.25.3.5.1.2.1", false); var b = e == null ? null : e[1] as byte[];
                    if (b == null) return null;
                    var r = Vide("snmp"); int a = b.Length > 0 ? b[0] : 0, c = b.Length > 1 ? b[1] : 0;
                    var m = Snmp(u, "1.3.6.1.2.1.25.3.2.1.3.1", false); if (m != null) r["modele"] = Texte(m[1]);
                    r["papier"] = (a & 0x40) != 0; r["capot"] = (a & 0x08) != 0; r["bourrage"] = (a & 0x04) != 0;
                    if ((c & 0x08) != 0) r["autre"] = "le bac de sortie est plein"; else if ((c & 0x80) != 0) r["autre"] = "le bac à papier n'est pas en place"; else if ((c & 0x20) != 0) r["autre"] = "une cartouche manque ou n'est pas reconnue";
                    var noms = Colonne(u, "1.3.6.1.2.1.43.11.1.1.6"); if (noms.Count > 0)
                    {
                        var genre = Colonne(u, "1.3.6.1.2.1.43.11.1.1.4"); var max = Colonne(u, "1.3.6.1.2.1.43.11.1.1.8"); var reste = Colonne(u, "1.3.6.1.2.1.43.11.1.1.9");
                        foreach (var k in noms.Keys)
                        {
                            object g, x, n; genre.TryGetValue(k, out g); max.TryGetValue(k, out x); reste.TryGetValue(k, out n);
                            if (g is int && (int)g == 4 || !(n is int) || (int)n < 0) continue;   // bac de récupération, ou niveau inconnu
                            int t = x is int && (int)x > 0 ? (int)Math.Round(100.0 * (int)n / (int)x) : (int)n; if (t > 100) continue;
                            Niveau(r, Texte(noms[k]), t);
                        }
                    }
                    if ((a & 0x10) != 0 && ((List<string>)r["encre"]).Count == 0) ((List<string>)r["encre"]).Add("encre");
                    return r;
                }
            }
            catch { return null; }
        }
        static void Niveau(Dictionary<string, object> r, string nom, int pour)
        {
            var n = Couleur(nom); if (n == null) return;
            ((List<string>)r["niveaux"]).Add(n + " " + pour + " %"); if (pour <= 1) ((List<string>)r["encre"]).Add(n);
        }
        // Le nom que le client comprend. null pour ce qui n'est pas de l'encre (tambour, kit d'entretien…).
        public static string Couleur(string s)
        {
            var t = s.ToLowerInvariant(); if (System.Text.RegularExpressions.Regex.IsMatch(t, "drum|tambour|fuser|waste|kit|roller|belt|maint|pad|imaging|unit[eé] ?photo")) return null;
            if (System.Text.RegularExpressions.Regex.IsMatch(t, "tri-?colou?r|couleurs|trois couleurs|color cart")) return "couleurs";
            if (t.Contains("cyan")) return "cyan"; if (t.Contains("magenta")) return "magenta"; if (t.Contains("yellow") || t.Contains("jaune")) return "jaune";
            if (t.Contains("black") || t.Contains("noir") || t.Contains("schwarz") || t == "k" || t == "bk") return "noir";
            return s.Length > 0 && s.Length < 30 ? s : "encre";
        }

        // ── IPP : Get-Printer-Attributes ──
        static void Attribut(Stream m, byte type, string nom, string val)
        {
            var n = Encoding.ASCII.GetBytes(nom); var v = Encoding.UTF8.GetBytes(val);
            m.WriteByte(type); m.WriteByte((byte)(n.Length >> 8)); m.WriteByte((byte)n.Length); m.Write(n, 0, n.Length); m.WriteByte((byte)(v.Length >> 8)); m.WriteByte((byte)v.Length); m.Write(v, 0, v.Length);
        }
        static Dictionary<string, object> ParIpp(string ip, string chemin)
        {
            try
            {
                var m = new MemoryStream(); m.Write(new byte[] { 2, 0, 0, 0x0B, 0, 0, 0, 1, 1 }, 0, 9);
                Attribut(m, 0x47, "attributes-charset", "utf-8"); Attribut(m, 0x48, "attributes-natural-language", "fr"); Attribut(m, 0x45, "printer-uri", "ipp://" + ip + ":631" + chemin);
                var l = new[] { "printer-make-and-model", "printer-state-reasons", "marker-names", "marker-levels", "marker-types" }; for (int i = 0; i < l.Length; i++) Attribut(m, 0x44, i == 0 ? "requested-attributes" : "", l[i]);
                m.WriteByte(3); var d = m.ToArray();
                var q = (HttpWebRequest)WebRequest.Create("http://" + ip + ":631" + chemin); q.Method = "POST"; q.ContentType = "application/ipp"; q.Timeout = q.ReadWriteTimeout = 4000; q.Proxy = null; q.ContentLength = d.Length; q.ServicePoint.Expect100Continue = false; q.AllowAutoRedirect = false;
                using (var s = q.GetRequestStream()) s.Write(d, 0, d.Length);
                var b = new MemoryStream(); using (var p = q.GetResponse()) using (var s = p.GetResponseStream()) s.CopyTo(b);
                return LireIpp(b.ToArray());
            }
            catch { return null; }
        }
        static Dictionary<string, object> LireIpp(byte[] b)
        {
            if (b.Length < 9 || b[2] > 3) return null;   // code d'erreur IPP
            var a = new Dictionary<string, List<object>>(); int p = 8; string nom = "";
            while (p < b.Length)
            {
                int t = b[p++]; if (t == 3) break; if (t < 0x10) continue;
                int n = b[p] << 8 | b[p + 1]; p += 2; if (n > 0) nom = Encoding.ASCII.GetString(b, p, n); p += n;
                int l = b[p] << 8 | b[p + 1]; p += 2; object v = null;
                if ((t == 0x21 || t == 0x23) && l == 4) v = b[p] << 24 | b[p + 1] << 16 | b[p + 2] << 8 | b[p + 3]; else if (t >= 0x40 || t == 0x30) v = Encoding.UTF8.GetString(b, p, l);
                p += l; if (v == null) continue; if (!a.ContainsKey(nom)) a[nom] = new List<object>(); a[nom].Add(v);
            }
            Func<string, List<object>> g = k => a.ContainsKey(k) ? a[k] : new List<object>();
            if (a.Count == 0) return null;
            var r = Vide("ipp"); var mo = g("printer-make-and-model"); if (mo.Count > 0) r["modele"] = Convert.ToString(mo[0]).Trim();
            foreach (var o in g("printer-state-reasons"))
            {
                var x = Convert.ToString(o).ToLowerInvariant(); if (x.EndsWith("-report")) continue;
                if (x.StartsWith("media-empty") || x.StartsWith("media-needed")) r["papier"] = true;
                else if (x.StartsWith("media-jam")) r["bourrage"] = true;
                else if (x.StartsWith("cover-open") || x.StartsWith("door-open") || x.StartsWith("interlock-open")) r["capot"] = true;
                else if (x.StartsWith("output-area-full")) r["autre"] = "le bac de sortie est plein";
                else if (x.StartsWith("input-tray-missing")) r["autre"] = "le bac à papier n'est pas en place";
                else if (x.StartsWith("marker-supply-empty") || x.StartsWith("toner-empty") || x.StartsWith("marker-supply-missing")) { if (!((List<string>)r["encre"]).Contains("encre")) ((List<string>)r["encre"]).Add("encre"); }
            }
            var ns = g("marker-names"); var ls = g("marker-levels"); var ts = g("marker-types");
            for (int i = 0; i < ns.Count && i < ls.Count; i++) { if (i < ts.Count && Convert.ToString(ts[i]).Contains("waste")) continue; int v = ls[i] is int ? (int)ls[i] : -1; if (v >= 0 && v <= 100) Niveau(r, Convert.ToString(ns[i]), v); }
            var enc = (List<string>)r["encre"]; if (enc.Count > 1) enc.Remove("encre");
            return r;
        }

        /// <summary>Cherche les imprimantes allumées sur le réseau : adresses où le port 9100 ou 631 répond.</summary>
        public static string[] Chercher(string basse, int ms)
        {
            var l = new List<Tuple<string, TcpClient, IAsyncResult>>();
            for (int i = 1; i < 255; i++) foreach (var port in new[] { 9100, 631 }) { var c = new TcpClient(); try { l.Add(Tuple.Create(basse + i, c, c.BeginConnect(basse + i, port, null, null))); } catch { c.Close(); } }
            System.Threading.Thread.Sleep(ms); var r = new List<string>();
            foreach (var x in l) { try { if (x.Item3.IsCompleted && x.Item2.Connected && !r.Contains(x.Item1)) r.Add(x.Item1); } catch { } try { x.Item2.Close(); } catch { } }
            return r.ToArray();
        }
    }
}
