// Photo Ratio Sorter - launcher (PhotoRatioSorter.exe)
// Starts PhotoRatioSorter.ps1 from the same folder in Windows PowerShell without a console window.
// The first argument (a folder from the Explorer right-click menu) is passed on as -InitialFolder.
// Build: tools\build-launcher.ps1 (uses the C# compiler that comes with Windows / .NET Framework 4)
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("Photo Ratio Sorter")]
[assembly: AssemblyProduct("Photo Ratio Sorter")]
[assembly: AssemblyDescription("Sorts photos into folders by aspect ratio")]

static class Launcher
{
    [STAThread]
    static int Main(string[] args)
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "PhotoRatioSorter.ps1");
        if (!File.Exists(script))
        {
            MessageBox.Show("PhotoRatioSorter.ps1 was not found next to this program:\n" + dir,
                "Photo Ratio Sorter", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }

        string powershell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System),
            @"WindowsPowerShell\v1.0\powershell.exe");
        if (!File.Exists(powershell)) powershell = "powershell.exe";

        string arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File " + Quote(script);
        string folder = GetFolderArgument();
        if (folder.Length > 0) arguments += " -InitialFolder " + Quote(folder);

        try
        {
            var info = new ProcessStartInfo(powershell, arguments);
            info.UseShellExecute = false;
            info.CreateNoWindow = true;
            info.WorkingDirectory = dir;
            Process.Start(info);
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox.Show("Could not start Windows PowerShell:\n" + ex.Message,
                "Photo Ratio Sorter", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    // The folder is read from the raw command line, not from args: in "F:\" the backslash would escape the
    // closing quote and break the standard argument parsing. Quotes and trailing backslashes are removed
    // ("F:\" becomes "F:"); the script adds the backslash back.
    static string GetFolderArgument()
    {
        string line = Environment.CommandLine.TrimStart();
        int end;
        if (line.StartsWith("\"")) { end = line.IndexOf('"', 1); end = end < 0 ? line.Length : end + 1; }
        else { end = line.IndexOf(' '); if (end < 0) end = line.Length; }
        string rest = line.Substring(end).Trim().Replace("\"", "").Trim();
        return rest.TrimEnd('\\');
    }

    static string Quote(string s) { return "\"" + s + "\""; }
}
