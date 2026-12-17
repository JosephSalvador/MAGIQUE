# Private file uploads

The asset upload endpoint accepts JPG, PNG, WebP and PDF files up to 10 MB.
Use `POST /api/v1/assets/upload-photo?businessUnitId=<guid>&subFolder=master-photos`
with a multipart field named `file` and an authenticated session with
`assets:create`. The response contains a file URL and SHA-256 hash.
Downloads require an authenticated session with `assets:read` and access to
the business unit. Store the URL with the relevant record. Clients must send
their bearer token when fetching the URL.

Production defaults to a private persistent Docker volume. Back up this
volume separately from PostgreSQL. It is not served as a public directory.
Existing uploads are not migrated automatically.

For private Cloudflare R2 storage, create a private bucket such as
`magiquegroup-proofs` with public access disabled. Create an R2 API token
with Object Read & Write restricted to that bucket. In the GitHub
`production` environment configure secrets `PRIVATE_R2_ACCESS_KEY_ID`
and `PRIVATE_R2_SECRET_ACCESS_KEY`, and variables `PRIVATE_R2_BUCKET`
and `PRIVATE_R2_ENDPOINT` (the HTTPS S3 endpoint ending in
`.r2.cloudflarestorage.com`). The next production API deployment activates
R2 automatically. Keep the local volume until its existing files have been
migrated and verified. Do not use the public media bucket for proofs.
