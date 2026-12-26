# Servers

Open Book runs on two Oracle Cloud Always Free micros: one for staging and one for production. This
page explains how they're set up, and how to rebuild either one from nothing.

## What they are

|                     | Staging                     | Production                     |
|---------------------|-----------------------------|--------------------------------|
| Public name         | `staging-open-book.nleffers.dev` | `open-book.nleffers.dev` |
| Oracle instance     | `open-book-staging`         | `open-book-production`         |
| Hostname            | `open-book-staging-vnic`    | `open-book-production-vnic`    |
| SSH name on the Mac | `open-book-staging`         | `open-book-production`         |

Both servers are the same:

- **Machine:** VM.Standard.E2.1.Micro: x86, 1 GB of memory, and 1/8 of an OCPU that, in Oracle's
  words, has "the ability to use additional CPU resources".
- **Operating system:** Canonical Ubuntu 24.04.
- **Region:** Oracle's free micros must be in the account's home region.
- **Network:** both share one VCN and its public subnet. The VCN and subnet were first named
  `open-desk-*`. Their DNS labels can't be changed, so they may still carry that name.
- **Address:** each has a reserved public IP, so a rebuilt server keeps its address and DNS doesn't
  change. The addresses aren't in this public repo.

There are two logins:

| User     | Key                       | Used by     | Can do                                                    |
|----------|---------------------------|-------------|-----------------------------------------------------------|
| `ubuntu` | `~/.ssh/openbook_admin`   | People      | Everything (sudo without a password)                      |
| `deploy` | `~/.ssh/openbook_deploy`  | Kamal       | Run Docker. No sudo, but the `docker` group is effectively root on the server |

Root login over SSH is off, and so are passwords.

## What sets them up

[`script/server-setup.sh`](../script/server-setup.sh) turns a fresh instance into one Kamal can
deploy to. It's safe to run again: each step checks first and changes only what's missing. It does
these, in order:

1. **Hostname:**
   - Sets the hostname and its `127.0.1.1` line in `/etc/hosts`.
   - Stops cloud-init from resetting either at boot. See "Oracle quirks" below.
2. **Packages:**
   - Installs all updates, including new kernels.
   - Keeps automatic security updates on.
3. **`rpcbind`:** stops and masks it. Only NFS uses it.
4. **Swap:** a 2 GB swap file, kept at Ubuntu's default swappiness.
5. **Docker:** installs it from Docker's apt repository, with container logs capped at 3 files of
   10 MB each.
6. **The `deploy` user and SSH:**
   - Creates `deploy` with only the deploy key.
   - Turns off root login.

It doesn't run the app, Postgres or backups. Kamal deploys the app and runs Postgres alongside it
(#9), and the app makes the backups (`docs/backups.md`).

## Rebuilding a server

Use this to replace a lost or broken server, or to practise. Every step except running the script is
done by hand.

### 1. Create the instance (Oracle console)

**Compute → Instances → Create instance:**

- **Name:** `open-book-staging` or `open-book-production`.
- **Image:** Canonical Ubuntu 24.04, marked "Always Free Eligible".
- **Shape:** VM.Standard.E2.1.Micro.
- **Networking:**
  - Use the existing VCN and its public subnet.
  - Turn on "Automatically assign public IPv4 address". It's replaced by the reserved IP in step 2.
  - Set the hostname to `open-book-staging-vnic` or `open-book-production-vnic`.
- **SSH key:** upload `~/.ssh/openbook_admin.pub`.

If Oracle says it's out of capacity, try another availability domain or wait. The account allows two
micros, so the old one has to be deleted before its replacement is created.

### 2. Move the reserved IP to it (Oracle console)

On the instance:

1. **Networking → Attached VNICs**, then the VNIC.
2. **IP administration**, then on the primary private IP **⋯ → Edit**:
   1. Set **Public IP type** to **No public IP**, then **Update**. This deletes the temporary address.
   2. **Edit** again, set **Public IP type** to **Reserved public IP**, choose the server's reserved
      IP, then **Update**.

If the old instance still exists, unassign the reserved IP from it first.

### 3. Forget the old host key (Mac)

The new server has a new SSH host key, so SSH warns that it changed. Here that's expected. Kamal
connects by hostname, so forget the key under both names:

```
ssh-keygen -R <reserved IP>
ssh-keygen -R staging-open-book.nleffers.dev   # or open-book.nleffers.dev
```

After step 4, add the new key under the hostname again, checking it matches the one SSH accepted
under the IP. `docs/deploying.md` has the commands.

### 4. Run the setup script (Mac)

From the repo:

```
scp script/server-setup.sh open-book-staging:
ssh -t open-book-staging "sudo SERVER_HOSTNAME=open-book-staging-vnic \
  DEPLOY_PUBKEY='$(cat ~/.ssh/openbook_deploy.pub)' bash server-setup.sh"
```

For production, use `open-book-production` and `open-book-production-vnic`. It takes a few minutes
on the micro and ends with "Setup done."

### 5. Reboot and check

Reboot it: `ssh open-book-staging sudo reboot`. This is the real test that everything survives a
restart, and a new kernel needs it anyway. Then check:

- **Hostname:**
  - `hostname` prints the `-vnic` name.
  - `grep 127.0.1.1 /etc/hosts` prints one line, with that name.
- **Swap:** `swapon --show` lists `/swapfile` at 2G.
- **`rpcbind`:** `systemctl is-active rpcbind.socket rpcbind.service` prints `inactive` twice.
- **Docker:** `systemctl is-active docker` prints `active`.
- **SSH:** `sudo sshd -T | grep permitrootlogin` prints `permitrootlogin no`.
- **Deploy login, from the Mac:**
  `ssh -i ~/.ssh/openbook_deploy -o IdentitiesOnly=yes deploy@<reserved IP> docker ps` works.
- **Web ports, from the Mac:** `nc -vz <reserved IP> 80` (and 443) gives "Connection refused"
  straight away when nothing is deployed yet: the server's REJECT rule answers. A timeout means the
  security list is blocking it.

### 6. Deploy

Run `bin/kamal setup -d staging` (or `-d production`); see `docs/deploying.md`. Kamal requests a new
HTTPS certificate on a fresh server. The Postgres data was on the old server, so the database starts
empty until it's restored from a backup (`docs/backups.md`).

## By hand, outside the script

- **DNS (Cloudflare, `nleffers.dev`):**
  - One A record per server, pointing at its reserved IP, set to **DNS only** (grey cloud). Kamal's
    proxy gets its own certificate from Let's Encrypt, which needs to reach the server directly on
    port 80.
  - No AAAA records: the servers have no IPv6 addresses.
  - The domain's CAA records already allow `letsencrypt.org`.
  - A rebuilt server keeps its reserved IP, so DNS doesn't change.
- **Email:** both environments send from `open-book-mail.nleffers.dev` through Resend (set up in #12).
- **Security list:** the VCN's public subnet allows SSH (22) in, plus TCP 80 and 443 from anywhere.
  Port 80 is needed for Let's Encrypt and for redirecting to HTTPS.
- **Reboots:** automatic reboots are off (decided Dec 18). When updates need a reboot, the server
  creates `/var/run/reboot-required`. Reboot by hand, staging first.

## Oracle quirks

- **cloud-init and the hostname:**
  - On every boot, cloud-init sets the hostname and rewrites `/etc/hosts` from Oracle's metadata.
    The metadata kept the name given at creation even after the hostname label was changed in the
    console.
  - The script turns both off in `/etc/cloud/cloud.cfg.d/99-zz-open-book-hostname.cfg`.
  - cloud-init reads that folder in name order, and the last file to set an option wins. Oracle's
    `99-oracle-compute-infra-datasource.cfg` sets `manage_etc_hosts: localhost`, so this file's name
    has to sort after it.
- **The `opc` user:** exists, but it's set up to tell anyone who logs in to use `ubuntu` instead.
- **Firewall:** Oracle's image ends INPUT and FORWARD with a REJECT rule, and loads them from
  `/etc/iptables/rules.v4` at boot.
  - Web traffic never reaches INPUT. Docker rewrites anything arriving on 80 or 443 to kamal-proxy's
    container, so it goes through FORWARD, where Docker puts its own rules ahead of the REJECT.
  - So the script doesn't open 80 or 443 in INPUT. It did at first; those rules carried no traffic
    and were removed from both servers (Dec 18).
  - The script never saves the live rules to the file, because once Docker runs, that would save
    Docker's rules too.
- **Idle reclaiming:** Oracle may reclaim a free instance that's idle for 7 days. A micro counts as
  idle when CPU at the 95th percentile and network use both stay under 20%. A quiet staging server
  could qualify. Rebuilding from this page is the recovery.
- **Capacity:** creating a micro can fail with "out of host capacity". Try another availability
  domain, or wait.
