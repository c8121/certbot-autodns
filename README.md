# certbot-autodns

Shell hooks for [Certbot](https://certbot.eff.org/) that solve the Let's Encrypt **DNS-01 challenge** through the **AutoDNS XML API** (InterNetX). 
This lets you obtain certificates for domains whose DNS is hosted at AutoDNS, without opening port 80.

## How it works

All challenge records are created in **one AutoDNS zone** (`AUTODNS_ZONE_NAME`, for example `acme.example.net`). Each domain that needs a certificate points its `_acme-challenge` name to that zone with a CNAME (challenge delegation, see [DNS setup](#dns-setup)).

1. `certbot-create-cert.sh` runs `certbot certonly --manual --preferred-challenges=dns` and registers the two hooks.
2. **Auth hook** (`autodns-auth.sh`): Certbot passes `CERTBOT_DOMAIN` and `CERTBOT_VALIDATION`. The hook looks up the zone (`autodns-get-zone.sh`) and adds the TXT record `_acme-challenge.<domain>.<AUTODNS_ZONE_NAME>` with the validation token.
3. The auth hook then queries `_acme-challenge.<domain>` on public resolvers (`AUTODNS_CHECK_RESOLVERS`) until all of them return the token through the CNAME, or until `AUTODNS_PROPAGATION_TIMEOUT` is reached.
4. Let's Encrypt validates the TXT record.
5. **Cleanup hook** (`autodns-clean.sh`): removes the TXT record again.
6. `certbot-renew-certs.sh` renews existing certificates later. Certbot reuses the stored hooks automatically and the script runs an optional `deploy.sh` afterwards.

## Files

| File | Purpose |
|---|---|
| `certbot-create-cert.sh` | Request a new certificate for a domain |
| `certbot-renew-certs.sh` | Renew all certificates and run `deploy.sh` if anything was renewed |
| `autodns-auth.sh` | Certbot auth hook: create the TXT record and wait until it is visible |
| `autodns-clean.sh` | Certbot cleanup hook: remove the TXT record |
| `autodns-test.sh` | Test the hooks without Certbot, using a random token |
| `autodns-get-zone.sh` | Helper: fetch zone name and system nameserver from AutoDNS |
| `autodns-common.sh` | Helper: check dependencies and load the `config` file |
| `req/*.xml` | AutoDNS XML request templates (`{{PLACEHOLDER}}` values are filled in by the scripts) |
| `config` | Your AutoDNS credentials and settings (you create this file; it is git-ignored) |
| `deploy.sh` | Optional post-renewal script (you create this file) |

## Requirements

- Linux with `bash`
- `certbot`
- `curl`
- `xpath` (Debian/Ubuntu package `libxml-xpath-perl`)
- `dig` (Debian/Ubuntu package `dnsutils`)
- `openssl` (only for `autodns-test.sh`)
- An AutoDNS account with API access and one zone managed there for the challenge records

```bash
sudo apt install certbot curl libxml-xpath-perl dnsutils openssl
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
   AUTODNS_ZONE_NAME="acme.example.net"
   AUTODNS_CHECK_RESOLVERS="1.1.1.1 8.8.8.8"
   AUTODNS_PROPAGATION_TIMEOUT=300
   AUTODNS_PROPAGATION_INTERVAL=10
   ```
   
   ```bash
   sudo chmod 600 /opt/certbot-autodns/config
   ```

   | Variable | Meaning |
   |---|---|
   | `AUTODNS_API_URL` | AutoDNS XML gateway URL |
   | `AUTODNS_CONTEXT` | AutoDNS context (usually `4` for the live system) |
   | `AUTODNS_USER` / `AUTODNS_PWD` | API user credentials |
   | `AUTODNS_ZONE_NAME` | The AutoDNS zone in which the `_acme-challenge` TXT records are created |
   | `AUTODNS_CHECK_RESOLVERS` | Space-separated DNS resolvers that must return the TXT value before Certbot continues |
   | `AUTODNS_PROPAGATION_TIMEOUT` | Optional: maximum seconds to wait for the TXT record (default `300`) |
   | `AUTODNS_PROPAGATION_INTERVAL` | Optional: seconds between checks, also the initial wait (default `10`) |

   The scripts also remove group/other permissions from `config` automatically on every run.

## DNS setup

For every domain you want a certificate for, create a CNAME in that domain's zone pointing into `AUTODNS_ZONE_NAME`. With `AUTODNS_ZONE_NAME="acme.example.net"`:

```
_acme-challenge.example.com.      CNAME  _acme-challenge.example.com.acme.example.net.
_acme-challenge.www.example.com.  CNAME  _acme-challenge.www.example.com.acme.example.net.
```

The certificate domain's zone does not need to be at AutoDNS, only `AUTODNS_ZONE_NAME` does. A CNAME is also required when the domain itself lies in `AUTODNS_ZONE_NAME`.

Create the CNAME **before** the first certificate request. If Let's Encrypt looks up the name while it does not exist yet, its resolver caches that "not found" answer (see [Troubleshooting](#troubleshooting)).

## Usage

All commands need root rights (Certbot writes to `/etc/letsencrypt`).

### Test the DNS setup

```bash
sudo /opt/certbot-autodns/autodns-test.sh <domain>
```

This creates a TXT record with a random value, waits until all resolvers in `AUTODNS_CHECK_RESOLVERS` return it, and removes it again. If it ends with "TXT record visible on all resolvers", the hooks and the CNAME work.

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

```bash
sudo systemctl stop certbot.timer
sudo systemctl disable certbot.timer
```

## Troubleshooting

**`NXDOMAIN looking up TXT for _acme-challenge.<domain>`, although `autodns-test.sh` succeeds**

Let's Encrypt uses its own resolvers, not the ones in `AUTODNS_CHECK_RESOLVERS`. If they looked up the name earlier while the CNAME or TXT record did not exist, they keep that negative answer cached. The negative-cache time is the lower of the SOA record's TTL and the last SOA field ("minimum"):

```bash
dig SOA example.com
dig SOA acme.example.net
```

Wait that long (often up to one hour) and try again, preferably with `--dry-run` first.

[unboundtest.com](https://unboundtest.com) queries a name with the same resolver software Let's Encrypt uses, with an empty cache. Run it for `_acme-challenge.<domain>` (type TXT) while a record exists, for example during a run of `autodns-test.sh`. If it fails as well, its log shows which nameserver or DNSSEC step is the problem.

**Check that every authoritative nameserver has the records**

```bash
for ns in $(dig +short NS example.com); do echo "$ns: $(dig +short +norecurse CNAME _acme-challenge.example.com @$ns)"; done
```

## Limitations

- Only one AutoDNS zone (`AUTODNS_ZONE_NAME`) is configured; all TXT records are created in that zone.
- The cleanup hook removes **all** TXT values for `_acme-challenge.<domain>`.
- Passing the check on `AUTODNS_CHECK_RESOLVERS` makes successful validation likely, but does not guarantee it, because Let's Encrypt uses its own resolvers.
- The auth hook does not evaluate the AutoDNS API response; it prints it and relies on the DNS check to detect failures.
- The renewal flag file is `/tmp/certbot-renewed`.
