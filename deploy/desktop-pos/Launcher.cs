using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

class Launcher {
    const string BaseUrl = "https://api.magiquegroup.com/api/v1/desktop/pos/";
    static readonly string Root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Magique","BarPOS");
    static readonly string Versions = Path.Combine(Root,"versions");
    static readonly string Active = Path.Combine(Root,"active.txt");
    static readonly string Seed = Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"seed");
    static readonly string[] Files = {"magique_pos.exe","flutter_windows.dll","vcruntime140.dll","vcruntime140_1.dll","msvcp140.dll","data/app.so"};
    public class Release { public string sha256 {get;set;} }
    static string Hash(string json) {
        string h = new JavaScriptSerializer().Deserialize<Release>(json).sha256;
        if (!Valid(h)) throw new InvalidDataException("Invalid release.");
        return h;
    }
    static bool Valid(string h) { return h!=null && System.Text.RegularExpressions.Regex.IsMatch(h,@"\A[a-f0-9]{64}\z"); }
    static bool Ready(string dir) {
        return Array.TrueForAll(Files,f=>File.Exists(Path.Combine(dir,f)));
    }
    static void Install(string h,string zip) {
        string dest=Path.Combine(Versions,h);
        if(!Ready(dest)) {
            using(var sha=SHA256.Create()) using(var file=File.OpenRead(zip))
                if(BitConverter.ToString(sha.ComputeHash(file)).Replace("-","").ToLowerInvariant()!=h)
                    throw new InvalidDataException("POS checksum mismatch.");
            string temp=Path.Combine(Versions,Guid.NewGuid().ToString("N"));
            ZipFile.ExtractToDirectory(zip,temp);
            if(!Ready(temp)) throw new InvalidDataException("Incomplete Windows POS package.");
            if(Directory.Exists(dest)) Directory.Move(dest,dest+".old-"+Guid.NewGuid().ToString("N"));
            Directory.Move(temp,dest);
        }
        File.WriteAllText(Active,h);
    }
    static void Log(Exception e) {
        try { File.AppendAllText(Path.Combine(Root,"startup.log"),DateTime.UtcNow.ToString("s")+" "+e.Message+Environment.NewLine); } catch {}
    }
    static void Update() {
        try {
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            using(var web=new WebClient()) {
                string h=Hash(web.DownloadString(BaseUrl+"manifest"));
                string zip=Path.Combine(Root,"update.zip");
                if(!Ready(Path.Combine(Versions,h))) web.DownloadFile(BaseUrl+"bundle/"+h,zip);
                Install(h,zip);
            }
        } catch(Exception e){Log(e);}
    }
    [STAThread] static void Main() {
        try {
            Directory.CreateDirectory(Versions);
            using(var mutex=new Mutex(false,@"Local\MagiqueBarPOSUpdater")) {
                bool owned;
                try {owned=mutex.WaitOne(0);} catch(AbandonedMutexException){owned=true;}
                string h=File.Exists(Active)?File.ReadAllText(Active).Trim():"";
                if(!Valid(h)||!Ready(Path.Combine(Versions,h))) {
                    if(!owned) throw new IOException("Installation in progress. Try again shortly.");
                    h=Hash(File.ReadAllText(Path.Combine(Seed,"manifest.json")));
                    Install(h,Path.Combine(Seed,h+".zip"));
                }
                string dir=Path.Combine(Versions,h);
                using(var pos=Process.Start(new ProcessStartInfo(Path.Combine(dir,"magique_pos.exe")){WorkingDirectory=dir,UseShellExecute=false})) {
                    if(pos.WaitForExit(4000) && pos.ExitCode!=0) throw new IOException("POS startup failed. Windows code "+pos.ExitCode);
                }
                if(owned){Update();mutex.ReleaseMutex();}
            }
        } catch(Exception e){Log(e);MessageBox.Show(e.Message,"Magique Bar POS",MessageBoxButtons.OK,MessageBoxIcon.Error);}
    }
}
