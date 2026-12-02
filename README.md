# certbot-autodns

Shell hooks for [Certbot](https://certbot.eff.org/) that solve the Let's Encrypt **DNS-01 challenge** through the **AutoDNS XML API** (InterNetX). 
This lets you obtain certificates for domains whose DNS is hosted at AutoDNS, without opening port 80.

## How it works

1. `certbot-create-cert.sh` runs `certbot certonly --manual --preferred-challenges=dns` and registers the two hooks.
2. **Auth hook** (`autodns-auth.sh`): Certbot passes `CERTBOT_DOMAIN` and `CERTBOT_VALIDATION`. The hook looks up the zone (`autodns-get-zone.sh`), adds a TXT record `_acme-challenge.<domain>` with the validation token, then waits 20 seconds for DNS propagation.
3. Let's Encrypt validates the TXT record.
4. **Cleanup hook** (`autodns-clean.sh`): removes the `_acme-challenge.<domain>` TXT record again.
5. `certbot-renew-certs.sh` renews existing certificates later. Certbot reuses the stored hooks automatically and the script runs an optional `deploy.sh` afterwards.

## Files

| File | Purpose |
|---|---|
| `certbot-create-cert.sh` | Request a new certificate for a domain |
| `certbot-renew-certs.sh` | Renew all certificates and run `deploy.sh` if anything was renewed |
| `autodns-auth.sh` | Certbot auth hook: create the TXT record |
| `autodns-clean.sh` | Certbot cleanup hook: remove the TXT record |
| `autodns-get-zone.sh` | Helper: fetch zone name and system nameserver from AutoDNS |
| `autodns-common.sh` | Helper: check dependencies and load the `config` file |
| `req/*.xml` | AutoDNS XML request templates (`{{PLACEHOLDER}}` values are filled in by the scripts) |
| `config` | Your AutoDNS credentials (you create this file; it is git-ignored) |
| `deploy.sh` | Optional post-renewal script (you create this file) |

## Requirements

- Linux with `bash`
- `certbot`
- `curl`
- `xpath` (Debian/Ubuntu package `libxml-xpath-perl`)
- An AutoDNS account with API access and the zone managed there

```bash
sudo apt install certbot curl libxml-xpath-perl
```

## Installation

1. Clone or copy the project to a permanent location, for example `/opt/certbot-autodns`. Certbot stores the absolute hook paths in its renewal config, so the folder should not move later.

   ```bash
   sudo git clone https://github.com/c8121/certbot-autodns /opt/certbot-autodns
   # or: sudo unzip certbot-autodns-main.zip -d /opt && sudo mv /opt/certbot-autodns-main /opt/certbot-autodns
   cd /opt/certbot-autodns
   ```

2. Make the scripts executable:

   ```bash
   sudo chmod +x *.sh
   ```

3. Create the `config` file next to the scripts:

   ```
   AUTODNS_API_URL="https://gateway.autodns.com"
   AUTODNS_CONTEXT=4
   AUTODNS_USER="username"
   AUTODNS_PWD="actual-password"
   AUTODNS_ZONE_NAME="example.com"
   ```
   
   ```bash
   sudo chmod 600 /opt/certbot-autodns/config
   ```

   | Variable | Meaning |
   |---|---|
   | `AUTODNS_API_URL` | AutoDNS XML gateway URL |
   | `AUTODNS_CONTEXT` | AutoDNS context (usually `4` for the live system) |
   | `AUTODNS_USER` / `AUTODNS_PWD` | API user credentials |
   | `AUTODNS_ZONE_NAME` | The zone in which the `_acme-challenge` TXT records are created |

   > Note: the example printed by `autodns-common.sh` when the config is missing shows a leading `$` before each variable name. Leave it out; the file is sourced by bash and must use plain `NAME="value"` assignments as shown above.

   The scripts also remove group/other permissions from `config` automatically on every run.

## Usage

All commands need root rights (Certbot writes to `/etc/letsencrypt`).

### Request a new certificate

```bash
sudo /opt/certbot-autodns/certbot-create-cert.sh <domain>
```

Examples:

```bash
# Single domain
sudo /opt/certbot-autodns/certbot-create-cert.sh example.com

# Subdomain
sudo /opt/certbot-autodns/certbot-create-cert.sh www.example.com
```

The certificate ends up in `/etc/letsencrypt/live/<domain>/` (`fullchain.pem`, `privkey.pem`).

The script accepts exactly one domain.

### Test against the staging environment

Add `--dry-run` to a direct Certbot call to test the setup without hitting Let's Encrypt's rate limits:

```bash
sudo certbot certonly --dry-run --manual --preferred-challenges=dns \
  --manual-auth-hook /opt/certbot-autodns/autodns-auth.sh \
  --manual-cleanup-hook /opt/certbot-autodns/autodns-clean.sh \
  -d example.com
```

### Run the hooks manually (debugging)

```bash
cd /opt/certbot-autodns
sudo CERTBOT_DOMAIN=example.com CERTBOT_VALIDATION=test123 ./autodns-auth.sh
dig +short TXT _acme-challenge.example.com
sudo CERTBOT_DOMAIN=example.com ./autodns-clean.sh
```

### Renew certificates

```bash
sudo /opt/certbot-autodns/certbot-renew-certs.sh
```

If at least one certificate was renewed, the script sources `deploy.sh` from the same folder (if it exists). Use it to reload services that use the certificates, for example:

```bash
# /opt/certbot-autodns/deploy.sh
systemctl reload nginx
systemctl restart postfix
```

### Automatic renewal (cron)

Run the renewal script daily; Certbot only renews certificates that are close to expiry:

```bash
# /etc/cron.d/certbot-autodns
30 3 * * * root /opt/certbot-autodns/certbot-renew-certs.sh >> /var/log/certbot-autodns.log 2>&1
```

If your distribution already ships a `certbot.timer` or `/etc/cron.d/certbot`, it will renew too, but without running `deploy.sh`. Disable it or keep only one of the two.

## Limitations

- Only one AutoDNS zone (`AUTODNS_ZONE_NAME`) is configured; all TXT records are created in that zone.
- The cleanup hook removes **all** TXT values for `_acme-challenge.<domain>`.
- The auth hook waits a fixed 20 seconds for DNS propagation. Increase the `sleep` in `autodns-auth.sh` if validation fails intermittently.
- The renewal flag file is `/tmp/certbot-renewed`.
