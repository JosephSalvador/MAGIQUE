# Magique deployment and automatic updates

## Decision

Use the Magique Hetzner VPS for the API and PostgreSQL, Cloudflare for DNS, HTTPS proxying, Pages and optionally R2, and the purchased Magique domain for all public addresses. Azure is out of scope. Use an installable web app (PWA) as the default zero-store-fee route for phones and computers. Keep native POS and field apps where hardware or verified offline workflows require them.

The target is automatic delivery after initial enrollment, whenever the operating system permits it. No universal zero-click native installation exists on unmanaged phones. Initial PWA installation is optional and requires a user action. A browser can always open the current deployed version online. Updates may wait for an open app to close or reach a safe restart point.

## Hetzner and Cloudflare layout

The purchased domain is magiquegroup.com. The supplied Cloudflare screenshot shows api.magiquegroup.com as a DNS-only A record pointing to 5.222.89.41 and a proxied R2 custom domain media.magiquegroup.com. Other hostnames below are proposals.

| Address | Destination |
| --- | --- |
| app.magiquegroup.com | Cloudflare Pages staff portal |
| clients.magiquegroup.com | Cloudflare Pages client portal |
| api.magiquegroup.com | Hetzner API through Caddy, currently DNS-only in screenshot |
| media.magiquegroup.com | Public R2 media custom domain |

Production is the current rollout. Staging is deferred. The supplied Hetzner screenshot shows a CX23 with 2 vCPU, 4 GB RAM and 40 GB disk. Verify available capacity on the live host before deployment.

Use magiquegroup-media for approved public assets and magiquegroup-backups for private encrypted backups. Keep proof attachments private in a private R2 bucket or private storage area with authenticated, tenant-authorized downloads. Do not expose sensitive proofs through the public media domain. Verify bucket access and existing object references before changing storage settings. The screenshot also shows mbos-media with existing objects; preserve it until migration is verified.

Use Cloudflare SSL Full (strict) with a valid origin certificate. Expose HTTPS and restrict origin access to Cloudflare where practical. Restrict SSH to authorized deployment and administrator IPs. Keep PostgreSQL on the private Docker network with no public port. Configure Caddy certificate issuance to work with the chosen firewall and DNS setup.

Run the API, PostgreSQL and Caddy using Docker Compose. Use encrypted off-site database and upload backups with retention and restore drills. Monitor disk space, memory, certificate expiry, API readiness and backup age. A single VPS is a single point of failure. Set recovery targets and size the server after measuring workload.

Existing Azure workflows include production and staging deployment and APK secret retrieval. Disable their deployment triggers before switching to Hetzner, then replace them with a gated GHCR and SSH pipeline using a restricted server account. The supplied SSH username is jchristopher. Verify the server host key independently and use a dedicated deployment key in GitHub production environment secrets. Keep production secrets on the server and CI secret store. Never commit local secret files. Rotate any password shared in chat.

## Distribution by device

| Device | Default route | Update behavior |
| --- | --- | --- |
| Web | Cloudflare Pages HTTPS | New version on next load; use a version check and safe reload after pending work is saved. |
| Android personal | PWA | Browser downloads new web assets. Optional native APK from R2 requires initial permission and may require confirmation for updates. |
| iPhone/iPad | Safari PWA | Open in Safari or add to Home Screen once. New web version loads when online and refreshed. Native App Store/custom distribution needs Apple membership; enterprise distribution has eligibility restrictions. |
| Windows desktop | Edge/Chrome PWA for general use; signed MSIX with App Installer for native POS | PWA uses web updates. MSIX can check automatically after initial install. Test silent behavior on target Windows policies and arrange trusted signing. |
| Managed Android terminals | Native APK with a managed device owner / MDM | Evaluate managed silent updates on supported devices. Enrollment and policy setup are required. Budget for management if needed. |

Do not promise native silent updates on personal Android or iOS. Android installer privileges and developer verification requirements vary by OS and distribution. Apple native in-house distribution is restricted to eligible internal use and has an annual fee. Client businesses should not receive an internal enterprise certificate.

## Branding

Use the supplied [Magique logo](https://magiquegroup.co.tz/wp-content/uploads/2026/11/MG.png) as the approved source once retrieved and visually checked. The image URL could not be verified by the research tool. Obtain the original PNG locally before generating assets. Store a reviewed copy in the repository so builds do not depend on the marketing site. Produce 192 and 512 pixel PWA icons, a padded maskable icon, 180 pixel Apple touch icon, favicon and native launcher icons. Check contrast, safe margins and legibility on real devices. Existing manifests and icons need a branding review for each app.

## Release pipeline

1. Establish separate staging and production environments, databases, storage prefixes, domains and secrets. Use the existing Docker Compose production file as a starting point on Hetzner. Replace Azure deployment jobs and Azure secret lookups before enabling production releases. Keep secrets in CI secret storage and protected server environment files.
2. Pin Flutter and .NET toolchains. On a release candidate run backend tests, Flutter analysis and tests, web builds and native builds. Test bar cash handover, PIN approval, shift rules, reports, offline replay and duplicate submissions.
3. Back up PostgreSQL and verify a restore to staging. Review migrations for compatibility with the previous app and API versions. Run migrations once with a controlled job before switching traffic. Avoid destructive schema changes during rollout.
4. Push the API image to GHCR with an immutable digest. A restricted SSH deployment identity pulls it onto Hetzner and starts the candidate alongside the current API. Verify readiness, database access, authentication and tenant isolation before switching Caddy upstreams. Keep the previous image and container available for rollback. Deploy web bundles to Cloudflare Pages with a build ID and retain previous assets during transition.
5. Configure web caching so the entry page and version metadata revalidate and versioned assets cache long-term. Verify browser service-worker behavior on Android, iOS and Windows. Do not force reload during a sale, cash handover or unsynced journal. Present a simple Swahili status and refresh at a safe boundary.
6. For native releases, create a durable private Android release keystore and encrypted CI secrets. All three inspected Gradle builds currently sign release with debug keys. Inventory installed signing certificates first. An existing debug-signed install cannot accept a differently signed update. Sync and export pending records before any controlled reinstall. Protect and back up signing keys. Use monotonically increasing version codes.
7. Publish immutable versioned APKs to R2, verify SHA-256 and signing identity, then atomically publish the channel manifest. Existing scripts overwrite a fixed APK key and the current updater launches an installer. Harden publication and update verification before broad rollout. Separate staging and production. For MSIX, use a trusted signing certificate and an App Installer feed, and test updates without interrupting shifts.
8. Pilot one venue and a small set of devices. Verify cash and stock totals against reports after an outage and reconnect. Roll out venue by venue after manager sign-off. Monitor failures, API health, sync backlog and version adoption. Roll back web/API revisions if needed. Native rollback generally requires a new higher-version signed release.

## Release controls

Use a compatibility window for old clients and API versions. Reject incompatible writes with a clear message only after checking and preserving pending offline data. Never silently delete a journal on update. Keep a read-only path for recovery and a manager reconciliation process. Native offline till functionality must be validated separately in browsers before treating the PWA as an equivalent replacement. Verify printers, scanners, secure storage, network loss, background suspension and device clock behavior on each supported device.

Define a pilot checklist covering login, role isolation, mandatory PINs, cashier confirmation, duplicate replay, inventory changes and daily sign-off. Confirm backups, alerts, rollback owner and support contact. Train staff in Swahili with short role-based screens. Show a visible connection and pending-sync indicator.

## Decisions and prerequisites

Confirm the purchased domain, Hetzner server IP and capacity, Cloudflare zone and account access, billing limits, device inventory and whether terminals are company-managed. Decide which hardware needs native apps and budget for trusted Windows signing or managed certificate deployment. Confirm the logo source and obtain the original if the URL remains inaccessible. No production deployment or purchases are made by this plan.

## References

- [Android alternative distribution](https://developer.android.com/distribute/marketing-tools/alternative-distribution)
- [Android installer update conditions](https://developer.android.com/reference/android/content/pm/PackageInstaller.SessionParams)
- [Apple business distribution](https://developer.apple.com/business/get-started/)
- [Apple enterprise eligibility](https://developer.apple.com/programs/enterprise/)
- [Apple membership fees](https://developer.apple.com/help/account/membership/program-enrollment/)
- [Windows automatic MSIX updates](https://learn.microsoft.com/en-us/windows/msix/app-installer/auto-update-and-repair--overview)
- [Apple Home Screen web apps](https://developer.apple.com/documentation/usernotifications/sending-web-push-notifications-in-web-apps-and-browsers?language=objc)
