using System;
using System.Linq;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Text;
using System.Web.Script.Serialization;

namespace AgentVirtuel
{
    /// <summary>Exécute les contrôles et les réparations (moteur/*.ps1) à l'intérieur du logiciel, sans fenêtre PowerShell.</summary>
    internal sealed class Moteur : IDisposable
    {
        readonly RunspacePool _pool;
        readonly string _source;
        readonly bool _admin;
        public static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };

        public Moteur(bool admin)
        {
            _admin = admin;
            // Les modules de Windows (imprimantes, réseau) refusent de se charger sans cela sur un PC grand public. Ne vaut que pour ce programme.
            Environment.SetEnvironmentVariable("PSExecutionPolicyPreference", "RemoteSigned");
            _source = string.Join("\r\n", new[] { "outils.ps1", "licence.ps1", "lire.ps1", "faire.ps1", "accelerer.ps1", "imprimante.ps1", "courrier.ps1", "fichiers.ps1", "reparer.ps1", "plus.ps1", "piece.ps1", "reglages.ps1" }.Select(n => Encoding.UTF8.GetString(Program.Ressource("moteur/" + n)).TrimStart('\uFEFF')));
            _pool = RunspaceFactory.CreateRunspacePool(1, 4);
            _pool.Open();
        }

        /// <summary>Appelle une fonction du moteur et rend sa réponse en JSON.</summary>
        public string Appeler(string quoi, string id, string p)
        {
            try
            {
                using (var ps = PowerShell.Create())
                {
                    ps.RunspacePool = _pool;
                    ps.AddScript("param($src,$adm,$quoi,$id,$p)\n$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue';$WarningPreference='SilentlyContinue'\nif(-not (Get-Command Appel-Agent -EA SilentlyContinue)){ . ([scriptblock]::Create($src)) }\n$global:ADM=$adm\nAppel-Agent $quoi $id $p | ConvertTo-Json -Depth 8 -Compress")
                      .AddArgument(_source).AddArgument(_admin).AddArgument(quoi).AddArgument(id ?? "").AddArgument(p ?? "");
                    var r = ps.Invoke().LastOrDefault(o => o != null);
                    foreach (var e in ps.Streams.Error) Program.Noter(quoi + " " + id + " : " + e + " ligne " + (e.InvocationInfo == null ? 0 : e.InvocationInfo.ScriptLineNumber));
                    if (r != null) return r.ToString();
                    return Echec("Windows n'a pas répondu.");
                }
            }
            catch (Exception ex)
            {
                var re = ex as RuntimeException;
                Program.Noter(quoi + " " + id + (re != null && re.ErrorRecord != null && re.ErrorRecord.InvocationInfo != null ? " ligne " + re.ErrorRecord.InvocationInfo.ScriptLineNumber : ""), ex);
                // Une explication prévue pour le client commence par « DIT: ».
                for (Exception x = ex; x != null; x = x.InnerException) if (x.Message.StartsWith("DIT:")) return Echec(x.Message.Substring(4));
                return Echec("Windows a refusé cette opération.", ex.Message);
            }
        }

        public static string Echec(string dit, string detail = "") { return Json.Serialize(new { ok = false, dit, detail }); }
        public void Dispose() { try { _pool.Close(); _pool.Dispose(); } catch { } }
    }
}
