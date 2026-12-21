using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;
using System.Runtime.InteropServices;
using System.Web.Script.Serialization;
using System.Windows.Forms;

class Launcher {
    const string BaseUrl = "https://api.magiquegroup.com/api/v1/desktop/pos/";
    static readonly string Root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Magique", "BarPOS");
    static readonly string Versions = Path.Combine(Root, "versions");
    static readonly string Active = Path.Combine(Root, "active.txt");
    static readonly string LastCheck = Path.Combine(Root, "last_check.txt");
    static readonly string Seed = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "seed");
    static readonly string[] Files = { "magique_pos.exe", "flutter_windows.dll", "vcruntime140.dll", "vcruntime140_1.dll", "msvcp140.dll", "data/app.so" };

    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr window, int command);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);

    static bool FocusExisting() {
        foreach (var running in Process.GetProcessesByName("magique_pos")) {
            using (running) {
                try {
                    if (running.MainWindowHandle == IntPtr.Zero ||
                        !running.MainModule.FileName.StartsWith(Versions + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) continue;
                    ShowWindowAsync(running.MainWindowHandle, 9);
                    SetForegroundWindow(running.MainWindowHandle);
                    return true;
                } catch {}
            }
        }
        return false;
    }

    public class Release { public string sha256 { get; set; } }

    sealed class UpdateDialog : Form {
        readonly ProgressBar _bar;
        readonly Label _status;

        public UpdateDialog() {
            Text = "Magique Bar POS - Updating";
            ClientSize = new Size(450, 165);
            StartPosition = FormStartPosition.CenterScreen;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            ControlBox = false;
            TopMost = true;
            BackColor = Color.White;

            string iconPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "app_icon.ico");
            if (File.Exists(iconPath)) {
                try { Icon = new Icon(iconPath); } catch {}
            }

            var title = new Label {
                Text = "Magique Bar POS is updating - please wait...",
                Font = new Font("Segoe UI", 11.5f, FontStyle.Bold),
                ForeColor = Color.FromArgb(15, 23, 42),
                Location = new Point(22, 18),
                Size = new Size(406, 26)
            };
            Controls.Add(title);

            var subtitle = new Label {
                Text = "Inasasisha Magique Bar POS - tafadhali subiri. Programu itafunguka yenyewe.",
                Font = new Font("Segoe UI", 8.8f),
                ForeColor = Color.FromArgb(71, 85, 105),
                Location = new Point(22, 48),
                Size = new Size(406, 22)
            };
            Controls.Add(subtitle);

            _bar = new ProgressBar {
                Location = new Point(22, 82),
                Size = new Size(406, 24),
                Minimum = 0,
                Maximum = 100,
                Style = ProgressBarStyle.Marquee,
                MarqueeAnimationSpeed = 25
            };
            Controls.Add(_bar);

            _status = new Label {
                Text = "Preparing update... / Inaandaa sasisho...",
                Font = new Font("Segoe UI", 9f),
                ForeColor = Color.FromArgb(30, 64, 175),
                Location = new Point(22, 118),
                Size = new Size(406, 24)
            };
            Controls.Add(_status);
        }

        public void SetProgress(string text, int percent) {
            _status.Text = text;
            if (percent >= 0 && percent <= 100) {
                if (_bar.Style != ProgressBarStyle.Continuous) _bar.Style = ProgressBarStyle.Continuous;
                _bar.Value = percent;
            } else {
                if (_bar.Style != ProgressBarStyle.Marquee) _bar.Style = ProgressBarStyle.Marquee;
            }
            Refresh();
            Application.DoEvents();
        }
    }

    static string Hash(string json) {
        var rel = new JavaScriptSerializer().Deserialize<Release>(json);
        string h = rel != null ? rel.sha256 : null;
        if (!Valid(h)) throw new InvalidDataException("Invalid release.");
        return h;
    }

    static bool Valid(string h) {
        return h != null && Regex.IsMatch(h, @"\A[a-f0-9]{64}\z");
    }

    static bool Ready(string dir) {
        return Array.TrueForAll(Files, f => File.Exists(Path.Combine(dir, f)));
    }

    static void Log(Exception e) {
        try { File.AppendAllText(Path.Combine(Root, "startup.log"), DateTime.UtcNow.ToString("s") + " " + e.Message + Environment.NewLine); } catch {}
    }

    static string DownloadStringWithTimeout(string url, int timeoutMs) {
        var req = (HttpWebRequest)WebRequest.Create(url);
        req.Timeout = timeoutMs;
        req.ReadWriteTimeout = timeoutMs;
        using (var resp = (HttpWebResponse)req.GetResponse())
        using (var stream = resp.GetResponseStream())
        using (var reader = new StreamReader(stream)) {
            return reader.ReadToEnd();
        }
    }

    static void DownloadFileWithProgress(string url, string outFile, UpdateDialog ui) {
        var req = (HttpWebRequest)WebRequest.Create(url);
        req.Timeout = 30000;
        req.ReadWriteTimeout = 180000;
        using (var resp = (HttpWebResponse)req.GetResponse())
        using (var input = resp.GetResponseStream())
        using (var output = File.Create(outFile)) {
            long total = resp.ContentLength;
            byte[] buffer = new byte[65536];
            long downloaded = 0;
            int lastTick = Environment.TickCount;
            int read;
            while ((read = input.Read(buffer, 0, buffer.Length)) > 0) {
                output.Write(buffer, 0, read);
                downloaded += read;
                int now = Environment.TickCount;
                if (ui != null && now - lastTick >= 100) {
                    lastTick = now;
                    double mb = Math.Round(downloaded / 1048576.0, 1);
                    if (total > 0) {
                        int pct = (int)Math.Min(100, (downloaded * 100L) / total);
                        double totalMb = Math.Round(total / 1048576.0, 1);
                        ui.SetProgress("Downloading update: " + pct + "% (" + mb.ToString("0.0") + " / " + totalMb.ToString("0.0") + " MB) - please wait...", pct);
                    } else {
                        ui.SetProgress("Downloading update: " + mb.ToString("0.0") + " MB - please wait...", -1);
                    }
                }
            }
        }
    }

    static void ExtractWithProgress(string zipPath, string destDir, UpdateDialog ui) {
        if (ui != null) ui.SetProgress("Installing update... / Inasakinisha sasisho...", -1);
        Exception extractError = null;
        var worker = new Thread(delegate() {
            try {
                ZipFile.ExtractToDirectory(zipPath, destDir);
            } catch (Exception ex) {
                extractError = ex;
            }
        });
        worker.IsBackground = true;
        worker.Start();
        while (worker.IsAlive) {
            Application.DoEvents();
            Thread.Sleep(50);
        }
        if (extractError != null) throw extractError;
    }

    static void Install(string h, string zip, UpdateDialog ui) {
        string dest = Path.Combine(Versions, h);
        if (!Ready(dest)) {
            if (ui != null) ui.SetProgress("Verifying update integrity... / Inahakiki sasisho...", -1);
            using (var sha = SHA256.Create())
            using (var file = File.OpenRead(zip)) {
                string actual = BitConverter.ToString(sha.ComputeHash(file)).Replace("-", "").ToLowerInvariant();
                if (actual != h) throw new InvalidDataException("POS checksum mismatch.");
            }
            string temp = Path.Combine(Versions, Guid.NewGuid().ToString("N"));
            ExtractWithProgress(zip, temp, ui);
            if (!Ready(temp)) throw new InvalidDataException("Incomplete Windows POS package.");
            if (Directory.Exists(dest)) Directory.Move(dest, dest + ".old-" + Guid.NewGuid().ToString("N"));
            Directory.Move(temp, dest);
        }
        File.WriteAllText(Active, h);
    }

    static void CheckDailyUpdate(bool interactive) {
        string today = DateTime.Now.ToString("yyyy-MM-dd");
        if (File.Exists(LastCheck) && File.ReadAllText(LastCheck).Trim() == today) {
            return;
        }
        UpdateDialog ui = null;
        try {
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
            string h = Hash(DownloadStringWithTimeout(BaseUrl + "manifest", 10000));
            if (!Ready(Path.Combine(Versions, h))) {
                if (interactive) {
                    ui = new UpdateDialog();
                    ui.Show();
                    ui.SetProgress("New update found! Downloading... / Sasisho jipya limepatikana!", 0);
                }
                string zip = Path.Combine(Root, "update.zip");
                DownloadFileWithProgress(BaseUrl + "bundle/" + h, zip, ui);
                Install(h, zip, ui);
                try { if (File.Exists(zip)) File.Delete(zip); } catch {}
                if (ui != null) ui.SetProgress("Update complete! Opening Magique Bar POS...", 100);
            } else {
                File.WriteAllText(Active, h);
            }
            File.WriteAllText(LastCheck, today);
        } catch (Exception e) {
            Log(e);
        } finally {
            if (ui != null) {
                try { ui.Close(); ui.Dispose(); } catch {}
            }
        }
    }

    [STAThread]
    static void Main() {
        Application.EnableVisualStyles();
        try {
            Directory.CreateDirectory(Versions);
            if (FocusExisting()) return;
            using (var mutex = new Mutex(false, @"Local\MagiqueBarPOSUpdater")) {
                bool owned;
                try { owned = mutex.WaitOne(0); } catch (AbandonedMutexException) { owned = true; }
                if (!owned) {
                    MessageBox.Show(
                        "Magique Bar POS is currently updating. Please wait a moment.\r\n\r\nMagique Bar POS inasasishwa kwa sasa. Tafadhali subiri.",
                        "Magique Bar POS - Updating",
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Information);
                    return;
                }
                try {
                    string h = File.Exists(Active) ? File.ReadAllText(Active).Trim() : "";
                    string seedHash = Hash(File.ReadAllText(Path.Combine(Seed, "manifest.json")));
                    string seedStamp = Path.Combine(Root, "seed-applied.txt");
                    bool newInstaller = !File.Exists(seedStamp) || File.ReadAllText(seedStamp).Trim() != seedHash;
                    if (!Valid(h) || !Ready(Path.Combine(Versions, h)) || newInstaller) {
                        UpdateDialog seedUi = new UpdateDialog();
                        try {
                            seedUi.Show();
                            seedUi.SetProgress("Setting up Magique Bar POS for first launch...", -1);
                            h = Hash(File.ReadAllText(Path.Combine(Seed, "manifest.json")));
                            Install(h, Path.Combine(Seed, h + ".zip"), seedUi);
                            File.WriteAllText(seedStamp, h);
                        } finally {
                            try { seedUi.Close(); seedUi.Dispose(); } catch {}
                        }
                    }

                    h = File.Exists(Active) ? File.ReadAllText(Active).Trim() : "";
                    if (!Valid(h) || !Ready(Path.Combine(Versions, h))) {
                        throw new IOException("No valid Magique Bar POS installation found.");
                    }
                    string dir = Path.Combine(Versions, h);
                    using (var pos = Process.Start(new ProcessStartInfo(Path.Combine(dir, "magique_pos.exe")) { WorkingDirectory = dir, UseShellExecute = false })) {
                        if (pos.WaitForExit(4000) && pos.ExitCode != 0) {
                            throw new IOException("POS startup failed. Windows code " + pos.ExitCode);
                        }
                    }
                    // Start the verified local app first. Connectivity must not
                    // delay the counter opening; download updates for next launch.
                    CheckDailyUpdate(false);
                } finally {
                    mutex.ReleaseMutex();
                }
            }
        } catch (Exception e) {
            Log(e);
            MessageBox.Show(e.Message, "Magique Bar POS", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
