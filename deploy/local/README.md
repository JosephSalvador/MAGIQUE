# Local production releases

The Windows task checks origin/main every five minutes while the configured user is signed in. It builds a clean Git snapshot, runs tests, and publishes the API, portal, client, Windows POS and Android POS. Local uncommitted changes are excluded. Each successful target is recorded under %LOCALAPPDATA%\MagiqueDeploy so a retry can resume.

## One-time setup

Run from the repository root in PowerShell.

```powershell
.\deploy\local\Initialize-LocalRelease.ps1
```

The initializer uses the existing Git login, production repository variables and verified SSH access. It currently enables Windows POS only. GitHub does not expose stored Actions secret values. API, web and Android publishing need their own credentials before those targets can be enabled. Never commit keys or credentials.

Install and start Docker Desktop with Linux containers. The release also needs Git, .NET 10, Flutter, Visual Studio Windows desktop tools, Android SDK and build tools, Python, Node.js/npm, OpenSSH and Inno Setup 6. Set the Inno compiler path in the initializer if installed elsewhere. The VPS must already be running the production stack and the Cloudflare Pages projects must exist.

The scheduled task is installed separately if needed.

```powershell
.\deploy\local\Install-LocalReleaseWatcher.ps1
```

## Commands

```powershell
# Build without publishing or running tests
.\deploy\local\Deploy-Production.ps1 -BuildOnly -SkipTests

# Release the latest origin/main after configuration
.\deploy\local\Deploy-Production.ps1

# Stop automatic checks
Disable-ScheduledTask -TaskName 'Magique Production Release'
```

Reports are written to %LOCALAPPDATA%\MagiqueDeploy\reports. Builds run sequentially. GitHub Actions can run separate jobs in parallel. Avoid running both production publishers for the same targets at once. Local deployment avoids GitHub Actions minutes, but existing hosting and service charges still apply.
