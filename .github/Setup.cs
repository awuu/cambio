// Cambio-Setup.exe: unpacks the app folder of this repository to a temporary folder and runs its install.ps1. Nothing else.
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;

[assembly: AssemblyTitle("Cambio Setup")]
[assembly: AssemblyProduct("Cambio")]
[assembly: AssemblyCompany("awuu")]
[assembly: AssemblyDescription("https://github.com/awuu/cambio")]
[assembly: AssemblyVersion("VERSION.0")]
[assembly: AssemblyFileVersion("VERSION.0")]
[assembly: AssemblyInformationalVersion("VERSION+COMMIT")]

static class Setup
{
    static int Main(string[] args)
    {
        Console.Title = "Cambio Setup";
        string dir = Path.Combine(Path.GetTempPath(), "Cambio-Setup-" + Guid.NewGuid().ToString("N")), zip = Path.Combine(dir, "cambio.zip");
        int code = 1;
        try
        {
            Directory.CreateDirectory(dir);
            using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream("cambio.zip")) using (FileStream f = File.Create(zip)) s.CopyTo(f);
            ZipFile.ExtractToDirectory(zip, Path.Combine(dir, "cambio"));
            StringBuilder a = new StringBuilder("-NoProfile -ExecutionPolicy Bypass -File \"" + Path.Combine(dir, @"cambio\app\install.ps1") + "\"");
            foreach (string x in args) a.Append(" \"" + x.Replace("\"", "") + "\"");
            ProcessStartInfo i = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"), a.ToString());
            i.UseShellExecute = false; i.WorkingDirectory = dir;
            using (Process p = Process.Start(i)) { p.WaitForExit(); code = p.ExitCode; }
        }
        catch (Exception e) { Console.WriteLine(e.Message); }
        try { Directory.SetCurrentDirectory(Path.GetTempPath()); Directory.Delete(dir, true); } catch (Exception) { }
        if (args.Length == 0) { Console.WriteLine(); Console.WriteLine("Press any key to close this window."); try { Console.ReadKey(true); } catch (InvalidOperationException) { } }
        return code;
    }
}
