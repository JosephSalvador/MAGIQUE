# Hetzner production setup

The prepared GitHub workflows target api.magiquegroup.com and the Hetzner host 5.222.89.41. No live server changes have been made. Confirm the existing Compose installation before the first deployment.

## Verify access

Rotate the password shared in chat. In the trusted Hetzner console, read the SSH host public key with `sudo cat /etc/ssh/ssh_host_ed25519_key.pub`. Verify its fingerprint using `sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`. Create a dedicated SSH deployment key and add only its public key to the deployment user's authorized_keys. Docker group access is effectively root access, so use a dedicated account and restrict its access.

In GitHub Settings → Environments → production, configure these variables and secrets.

| Type | Name | Value |
| --- | --- | --- |
| Variable | VPS_HOST | 5.222.89.41 |
| Variable | VPS_USER | jchristopher, or a dedicated deployment user |
| Variable | VPS_DEPLOY_DIR | Absolute directory containing docker-compose.prod.yml and .env |
| Secret | VPS_SSH_KEY | Private deployment key |
| Secret | VPS_KNOWN_HOSTS | Verified known_hosts entry for the server |
| Variable | BACKUP_AGE_RECIPIENT | Public age recipient for backup encryption |
| Secrets | R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_ENDPOINT | R2 credentials scoped to the private backup bucket |
| Secrets | CLOUDFLARE_API_TOKEN, CLOUDFLARE_ACCOUNT_ID | Cloudflare Pages deployment credentials |

The API workflow assumes an existing Compose API container, a server-side .env file and permission to pull the GHCR image. Configure registry read access on the server if the package is private. Initial installation requires a separate reviewed setup. Verify API health, database backup restoration and rollback before enabling automatic releases.

The backup workflow streams a PostgreSQL dump through age encryption to magiquegroup-backups. Keep the age private key offline and test decryption and restoration. Run the workflow manually first. This backs up the database only. Arrange separate object backups for uploaded proofs.

The repository variables VPS_AUTODEPLOY and VPS_BACKUPS_ENABLED enable push deployment and scheduled backups respectively when set to true. Leave them unset until verification is complete. Manual workflow dispatch can also deploy or back up. Environment protection rules can require approval.

## Storage and domains

The existing R2 storage service returns public URLs. Do not switch sensitive proof uploads to media.magiquegroup.com. Configure private proof storage and authenticated tenant-authorized retrieval before enabling production proof uploads. Preserve existing mbos-media objects and references during migration. Use magiquegroup-media for public files and magiquegroup-backups for encrypted backups.

The staff and client Pages workflows target new projects magique-group-production and magique-group-clients-production. The existing magique-business-os and magique-client-portal projects remain untouched for future Azure staging. Run the two web workflows manually after committing the reviewed changes to GitHub. They create the new projects if absent. After a successful first deployment, connect app.magiquegroup.com and clients.magiquegroup.com to their respective projects in Cloudflare Pages. Verify CORS and TLS. Existing screenshots show api.magiquegroup.com as DNS-only. Enable proxying only after validating origin TLS and firewall access.

Web push deployments are gated by the repository variable PAGES_AUTODEPLOY=true. Leave it unset until the initial production rollout has been verified. Azure staging workflows remain archived for later reconfiguration.

## Release limitations

The API script replaces the running API container and checks public health. It attempts to restore the previous image if the check fails. Database migrations may be irreversible, and a container rollback cannot undo them. Verify migration compatibility and backups before deployment. The script does not guarantee uninterrupted service. Web deployments are separate workflows and require safe client refresh handling for pending sales.
