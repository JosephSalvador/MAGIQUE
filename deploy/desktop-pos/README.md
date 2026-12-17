# Magique Bar POS for Windows

Production publishes the Windows x64 starter at
`https://api.magiquegroup.com/api/v1/desktop/pos/starter`.
Extract the ZIP and run `Magique Bar.cmd`. The launcher installs the
bundled release into the current user's LocalAppData directory and checks
for a newer production release on each launch. No administrator rights
are required. Keep the extracted launcher folder.

The launcher validates downloaded bundles against the SHA-256 in the
HTTPS production manifest. If the server is unavailable it uses the last
installed release or the bundled seed. Running sales sessions are never
terminated for an update. The next launch applies the latest release.

Windows binaries are currently unsigned. Windows or organizational
security policy may block scripts or show warnings. A trusted code-signing
certificate would be needed for signed Windows binaries.
