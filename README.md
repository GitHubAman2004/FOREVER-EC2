# FOREVER-EC2

AWS EC2 version of [FOREVER-2FA](https://github.com/GitHubAman2004/FOREVER-2FA) (which stays on Render). Forever e-commerce store (customer site, admin panel and Node/Express backend) with two-factor login: after the password is checked, a 6 digit code is emailed to the user and must be entered to finish signing in.

## 🌐 Live on AWS

| What | Address |
|---|---|
| Shop website | **https://forever-aman.duckdns.org** |
| Admin panel | **https://forever-aman.duckdns.org/admin/** |
| Backend API (example) | https://forever-aman.duckdns.org/api/product/list |

✅ **Status (Nov 2026):** fully working on AWS: website, 2FA email login, cart and orders, chatbot, admin panel, HTTPS.

The server is only switched **on when needed** (see [Quick reference](#-quick-reference)). While it is stopped, these addresses don't load.

```
Visitor's browser
      │  https://forever-aman.duckdns.org   (DuckDNS name → 13.207.220.194)
      ▼
┌──────── AWS EC2 · t3.micro · Ubuntu 26.04 · Mumbai · Elastic IP 13.207.220.194 ────────┐
│ Security group: 80 + 443 open to all · 22 (SSH) only my IP + EC2 Instance Connect     │
│                                                                                       │
│  Nginx  (HTTPS certificate from Let's Encrypt, http → https, gzip, caching)           │
│    ├── /          → shop website files   (/var/www/forever/site)                      │
│    ├── /admin/    → admin panel files    (/var/www/forever/site/admin)                │
│    └── /api/...   → Node/Express backend on 127.0.0.1:4000 (kept alive by PM2)        │
└───────────────────────────────────────────────────────────────────────────────────────┘
      │
      ├─▶ MongoDB Atlas (same database as the Render version)
      ├─▶ Cloudinary (images), Stripe / Razorpay (payments)
      ├─▶ Gemini + Groq (chatbot)
      └─▶ Brevo / Gmail (2FA emails)
```

## 📚 Other documents

- [DEPLOY-EC2.md](DEPLOY-EC2.md): every command to build this setup again from zero.
- [RESUME-BULLET-EXPLAINED.md](RESUME-BULLET-EXPLAINED.md): the resume line explained word by word, for interviews.
- [LEARNING-NOTES.md](LEARNING-NOTES.md): the story of getting 2FA email login working on the Render version.

## ⚡ Quick reference

**Start the server** (e.g. ~5 minutes before a demo)
1. AWS console → region **Asia Pacific (Mumbai)** → EC2 → Instances → tick `i-049d820a77b433ca6` → **Instance state → Start**.
2. Wait for **Running** and **3/3 checks passed** (1–2 min). Nginx and the backend (PM2) start by themselves. Nothing to type.

**Stop the server** (to save money): tick the instance → **Instance state → Stop**. Never *Terminate* (that deletes it).

**Nothing to change after Stop/Start:** the Elastic IP keeps the address `13.207.220.194`, so DuckDNS (`forever-aman.duckdns.org → 13.207.220.194`), the HTTPS certificate and the website settings all stay valid. Only if the Elastic IP is ever *released* would the address change; then update the IP on duckdns.org.

**Log in to the server**: tick the instance → **Connect** → *EC2 Instance Connect* → user `ubuntu` → **Connect**. Every login starts in the home folder (`~`).

**Useful commands on the server**

| Command | What it does |
|---|---|
| `pm2 status` | is the backend running? (`online`) |
| `pm2 logs forever-backend` | live backend logs (Ctrl+C to leave) |
| `pm2 restart forever-backend` | restart the backend, e.g. after editing `backend/.env` |
| `curl http://localhost:4000` | backend answers `API Working` |
| `sudo nginx -t && sudo systemctl reload nginx` | test and apply Nginx settings |
| `sudo tail -n 50 /var/log/nginx/error.log` | Nginx errors |
| `free -h` | memory and swap |
| `sudo certbot renew --dry-run` | check the HTTPS certificate can renew |

**Put new code live** (after pushing changes to this repo)
```bash
cd ~/FOREVER-EC2 && git pull
```
```bash
cd ~/FOREVER-EC2/backend && npm ci --omit=dev && pm2 restart forever-backend
```
```bash
bash ~/FOREVER-EC2/deploy/build-frontends.sh
```
(Only the parts that changed are needed: the 2nd line for backend changes, the 3rd for website or admin changes.)

**Where things live on the server**

| Thing | Location |
|---|---|
| Code | `/home/ubuntu/FOREVER-EC2` |
| Backend secrets | `/home/ubuntu/FOREVER-EC2/backend/.env` (locked with `chmod 600`, never in GitHub) |
| Built website + admin | `/var/www/forever/site` |
| Nginx settings | `/etc/nginx/sites-available/forever-api` (copy of `deploy/nginx-forever-full.conf`) |
| HTTPS certificate | `/etc/letsencrypt/live/forever-aman.duckdns.org/` (renews automatically) |
| PM2 saved app list | `/home/ubuntu/.pm2/dump.pm2` (started at boot by `pm2-ubuntu.service`) |

## 📓 AWS deployment journal

What happened while moving this project to AWS, in order, and **why** each thing was done. Read this to remember the decisions later. The full commands are in [DEPLOY-EC2.md](DEPLOY-EC2.md).

### Why this repo exists

- `FOREVER-2FA` is the original project. Its backend runs on **Render**, its frontend and admin on **Vercel**. It stays **untouched** so the live site keeps working.
- `FOREVER-EC2` (this repo) is a full copy, with all the commit history, plus the AWS files. All AWS experiments happen here, so nothing can break the Render version.

| | Render version | AWS version (this repo) |
|---|---|---|
| Repo | FOREVER-2FA | FOREVER-EC2 |
| Backend | Render | AWS EC2 |
| Frontend / admin | existing Vercel projects | served by **Nginx on EC2**: website at `/`, admin at `/admin/` |

### 🎯 Goal: show the teacher Render vs EC2 (cold start)

Both backends run **at the same time**, on purpose:

| | Render (free plan) | AWS EC2 |
|---|---|---|
| When nobody has visited for ~15 minutes | the server **goes to sleep** | stays **always on** |
| First visit after that | Render must wake it up first: **~50–90 seconds** ("cold start") | answers in **under a second** |
| Later visits | fast | fast |

**Cold start** = the delay while a sleeping server is started up again before it can answer. Users see a spinner for over a minute, and many leave.

**How to run the demo**

1. Don't open the Render site for at least 20 minutes, so it falls asleep.
2. On the laptop, open Terminal and time the same API on both (`-w "%{time_total}"` prints how many seconds the whole request took):
   ```bash
   curl -o /dev/null -s -w "Render: %{time_total} s\n" https://<render-backend-url>/api/product/list
   ```
   ```bash
   curl -o /dev/null -s -w "EC2: %{time_total} s\n" https://forever-aman.duckdns.org/api/product/list
   ```
3. Or in the browser: open DevTools (Cmd+Option+I) → **Network** tab → load each URL → compare the **Time** column.
4. Run both again straight away: now both are fast, which proves the difference is the sleep, not the code (both run the same code and use the same MongoDB database).

Both backends share one MongoDB database, so products, users and orders are the same on both. When keys are changed later, update them on **both** Render and EC2.

### 🔌 How the server is used: on only when needed

The EC2 server is **not** left on all the time. The plan:

1. Before using it (e.g. before the demo): AWS console → tick the instance → **Instance state → Start**. Wait ~2 minutes for *Running* and *3/3 checks passed*.
2. On boot, **PM2 starts the backend automatically** (set up with `pm2 save` + `pm2 startup`) and **Nginx starts automatically** (Ubuntu does this by default). No login or commands needed.
3. While the server is on, the backend is always awake, so every request (including the first) answers in well under a second.
4. When finished: **Instance state → Stop**. The computer itself costs nothing while stopped (only the disk and the Elastic IP, a few dollars a month). The address stays `13.207.220.194`.

Note: while the instance is **stopped**, the EC2 URL doesn't load at all (it isn't slow, it's off). So for the demo, start it a few minutes before class.

### Why move the backend to EC2

| Problem on Render's free plan | How EC2 solves it |
|---|---|
| Server **sleeps**, so the first request takes ~50 s | EC2 is always on |
| Email ports (SMTP) are **blocked**, so we had to use Brevo | EC2 allows port 587, so Gmail SMTP works too |
| IP address keeps **changing**, so we can't whitelist it | **Elastic IP** is fixed, so Atlas and Brevo can allow just that one address |
| Little control | Full Linux server: Redis cache, logs, Nginx, anything |

Trade-off: we now look after the server ourselves (updates, restarts, security).

### What was added to this repo

| File | What it is | Why |
|---|---|---|
| `deploy/build-frontends.sh` | builds the website and admin panel on the server and copies them to `/var/www/forever/site` | one command instead of many; writes `frontend/.env` and `admin/.env` itself (only the public backend URL and public Razorpay key id) |
| `deploy/nginx-forever-full.conf` | final Nginx settings: website + admin + API + HTTPS | replaces the first, API-only `nginx-forever-api.conf` |
| `DEPLOY-EC2.md` | step-by-step deployment guide | so every step can be repeated |
| `backend/ecosystem.config.cjs` | PM2 settings | keeps Node running, restarts it after crashes or reboots. `.cjs` because `package.json` uses ES modules |
| `deploy/nginx-forever-api.conf` | Nginx settings | Nginx takes public traffic on ports 80/443 and passes it to Node on port 4000. Raises the upload limit to 20 MB, because product images failed with the 1 MB default |

### Progress log

| # | Step | Status | Why / notes |
|---|---|---|---|
| 1 | Launched EC2 instance `i-049d820a77b433ca6`, region **ap-south-1 (Mumbai)**, `t3.micro`, Ubuntu | ✅ | `t3.micro` is free-tier eligible. Mumbai is the closest region, for low latency |
| 2 | Security group `launch-wizard-1`: SSH from *My IP* only; HTTP + HTTPS from anywhere; port 4000 **closed** | ✅ | SSH open to the world invites login attacks. Visitors need 80/443. Node stays private behind Nginx |
| 3 | Allocated **Elastic IP `13.207.220.194`** and associated it with the instance | ✅ | the normal public IP changes on every stop/start, and a fixed one is needed for Atlas, DuckDNS and the frontend |
| 4 | SSH rule for **EC2 Instance Connect**: prefix list `com.amazonaws.ap-south-1.ec2-instance-connect` (`pl-0fa83cebf909345ca`), description "browser terminal". Security group now has 4 inbound rules | ✅ | college and hostel wifi have different IPs, so *My IP* breaks when moving. The browser terminal works from any network, even if port 22 is blocked |
| 5 | Logged in via **EC2 Instance Connect** (user `ubuntu`, Ubuntu 26.04) and ran `sudo apt update && sudo apt upgrade -y`; then `sudo reboot` | ✅ | install security fixes first. The upgrade installed a new Linux kernel, which only takes effect after a reboot |
| — | *Paused for exams: instance **stopped** (Instance state → Stop). Restarted on 27 Nov 2026 (Instance state → Start); Elastic IP kept the same address* | ⏸️ | stopping = shutting down a laptop; files stay, and the computer itself costs nothing while off (disk + Elastic IP still cost a little) |
| 6a | Added the Node.js 22 download source: `curl -fsSL https://deb.nodesource.com/setup_22.x \| sudo -E bash -` → *Repository configured successfully* | ✅ | Ubuntu's built-in Node is old; this tells `apt` where to get Node 22. It does not install Node yet |
| 6b | `sudo apt install -y nodejs git nginx`, checked with `node -v && npm -v && git --version && nginx -v` → **Node v22.23.5, npm 10.9.9, git 2.53.0, nginx 1.28.3** | ✅ | Node runs the backend (npm installs its libraries), git downloads the code from GitHub, Nginx is the front door |
| 6c | `sudo npm install -g pm2` → **PM2 7.1.2**. `free -h` showed **Mem 908Mi total, 441Mi available, Swap 0B** | ✅ | PM2 keeps the backend running 24/7, restarts it after crashes and reboots. `-g` = install as a command usable anywhere |
| 6d | Added 1 GB swap (`fallocate` → `chmod 600` → `mkswap` → `swapon` → add to `/etc/fstab`). `free -h` → **Swap 1.0Gi** | ✅ | swap = part of the disk used as backup memory. With only ~440 MB free RAM, `npm install` could freeze the server |
| 6e | Installed waiting updates (`sudo apt upgrade -y`) and restarted (`sudo reboot`) because the login screen said *System restart required*. After reconnecting: Ubuntu 26.04.1 LTS, disk 29% of 13.4 GB used, no restart warning | ✅ | finish updates while nothing important is running yet |
| 7a | `cd ~ && git clone https://github.com/GitHubAman2004/FOREVER-EC2.git` → 294 objects, 8.62 MiB. `ls ~/FOREVER-EC2` shows admin, backend, deploy, frontend and the docs. Swap still 1.0Gi after the restart | ✅ | copies the code from GitHub onto the server; the repo is public, so no password was needed |
| 7b | `cd ~/FOREVER-EC2/backend && npm ci --omit=dev` → **added 228 packages in 6s**; `ls` shows `node_modules` | ✅ | installs the backend's libraries (express, mongoose…) at the exact versions in `package-lock.json`; `--omit=dev` skips test-only tools |
| 8 | Created `backend/.env` with one paste (`cat > .env <<'EOF' … EOF`), values from Render → Environment, plus `PORT=4000`; moved it into `backend/`; `chmod 600 .env` (`-rw-------`); 19 filled variables; Stripe key fixed in nano; check `grep -c '•' .env` → `0` | ✅ | secrets are never in GitHub |
| 9 | Checked MongoDB Atlas → **Security → Database & Network Access → IP Access List**: `0.0.0.0/0` (Allow All) is already **Active**, so EC2 is allowed; nothing added | ✅ | Atlas only accepts listed IPs. `0.0.0.0/0` = every address. Safer later: add `13.207.220.194` and the Render addresses, then remove `0.0.0.0/0` |
| 10a | First test by hand: `node server.js` → *REDIS_URL not set, caching disabled* / **Server started on PORT : 4000** / **DB Connected**; stopped with Ctrl+C | ✅ | proves the keys and the database connection work before handing it to PM2 |
| 10b | `pm2 start ~/FOREVER-EC2/backend/ecosystem.config.cjs` (full path, works from any folder) → `forever-backend` **online**, 0 restarts, ~50–77 MB memory | ✅ | runs the backend in the background, separate from the terminal window |
| 10c | `curl http://localhost:4000` → **API Working**. `pm2 save` → saved in `/home/ubuntu/.pm2/dump.pm2`. `sudo env PATH=$PATH:/usr/bin pm2 startup systemd -u ubuntu --hp /home/ubuntu` → created `pm2-ubuntu.service`, *Command successfully executed* | ✅ | `pm2 save` = remember which apps to run; `pm2 startup` = Ubuntu (systemd) starts PM2 at every boot, and PM2 then runs `pm2 resurrect` to bring the saved apps back |
| 10d | Reboot test: `sudo reboot`, reconnected, ran only `pm2 status ; curl http://localhost:4000` → `forever-backend` **online**, uptime 27s, 0 restarts, **API Working** | ✅ | proves the backend comes back by itself after the instance is started |
| 11a | Nginx: `sudo cp ~/FOREVER-EC2/deploy/nginx-forever-api.conf /etc/nginx/sites-available/forever-api`; `sudo ln -s … /etc/nginx/sites-enabled/`; `sudo rm -f /etc/nginx/sites-enabled/default`; `sudo nginx -t` → *syntax is ok / test is successful*; `sudo systemctl reload nginx` | ✅ | Nginx = the public "front door" on port 80; `sites-available` holds settings files, `sites-enabled` holds shortcuts to the ones in use; `nginx -t` checks for typos before applying |
| 11b | Opened in the laptop browser: `http://13.207.220.194/` → **API Working**; `http://13.207.220.194/api/product/list` → `{"success":true,"products":[…]}` from MongoDB (browser shows *Not Secure* = plain HTTP) | ✅ | Nginx listens on the public port 80 and passes requests to Node on the private port 4000 |
| 12a | Free domain from DuckDNS (signed in with Google, passed the reCaptcha): **`forever-aman.duckdns.org` → `13.207.220.194`** | ✅ | HTTPS certificates are given to names, not bare IP addresses; DuckDNS gives a free name that points to the Elastic IP |
| 12b | `http://forever-aman.duckdns.org` opened in the browser (API Working). Set `server_name forever-aman.duckdns.org;` with `sudo sed -i …`, `nginx -t` OK, reloaded | ✅ | certbot finds the Nginx block by its `server_name` to install the certificate there |
| 12c | `sudo apt install -y certbot python3-certbot-nginx`, then `sudo certbot --nginx -d forever-aman.duckdns.org` (email, agree to terms Y, share email N) → **Successfully deployed certificate … enabled HTTPS on https://forever-aman.duckdns.org**. Certificate in `/etc/letsencrypt/live/forever-aman.duckdns.org/`, expires **2027-02-27**, auto-renewal scheduled | ✅ | Let's Encrypt = free certificate issuer; certbot gets the certificate, edits the Nginx file for port 443, and renews it automatically every ~60–90 days |
| 12d | Browser check: `https://forever-aman.duckdns.org` showed 🔒 + API Working; `sudo certbot renew --dry-run` → *all simulated renewals succeeded* | ✅ | HTTPS encrypts passwords and 2FA codes; browsers also block an `https://` page from calling an `http://` API (mixed content) |
| 13 | **Decision: plan A** — serve the website and admin panel from EC2 with Nginx (matches the resume line *"Nginx to serve the frontend"*), instead of new Vercel projects | ✅ | one domain for everything: no CORS setup, one HTTPS certificate, no extra Vercel projects |
| 13a | Code: `admin/vite.config.js` reads `VITE_BASE_PATH` (`/admin/` on EC2, `/` locally); `admin/src/main.jsx` sets `<BrowserRouter basename>` from it. Added `deploy/build-frontends.sh` and `deploy/nginx-forever-full.conf`; both builds and all routes tested before pushing | ✅ | the admin app must know it lives under `/admin/`, otherwise its files and pages point to the wrong place |
| 13b | On the server: `cd ~/FOREVER-EC2 && git pull` (5 files), then `bash deploy/build-frontends.sh` → website and admin built (admin: *built in 3.07s*), copied to `/var/www/forever/site`, *==> done* | ✅ | builds both React apps and copies them to `/var/www/forever/site` (Nginx can't read inside `/home/ubuntu`) |
| 13c | `sudo cp deploy/nginx-forever-full.conf /etc/nginx/sites-available/forever-api && sudo nginx -t && sudo systemctl reload nginx` → *syntax is ok / test is successful*, reloaded | ✅ | website `/`, admin `/admin/`, API `/api/`, http→https redirect, gzip compression, 1-year caching of built files |
| 13d | Test in the browser: website, http→https, login with 2FA email, cart + COD order, chatbot, admin login + orders + add product | ✅ everything worked | test orders/products also appear on the Render site (shared database); delete them afterwards |
| 14 | After the demo: create new keys (MongoDB password, Gmail app password, Brevo, Gemini, Groq, Cloudinary, Stripe/Razorpay test keys, long random `JWT_SECRET`, stronger admin password) and update them on **both** Render and EC2 | ⬜ | the old keys were shared in screenshots/chat |

### Lessons learned

- The **Associate this Elastic IP address** button only shows in the green banner right after allocating. If the banner is closed, tick the IP's checkbox → **Actions → Associate Elastic IP address**.
- *My IP* in a security group is your IP **at that moment**. On college/hostel wifi it changes, so use the browser terminal or edit the rule again.
- When adding the prefix-list rule, type into the small 🔍 **Source** box inside the rule row, not the big AWS search bar at the top of the page (that one searches all of AWS and changes nothing).
- The Source dropdown offers two prefix lists: pick the plain `...ap-south-1.ec2-instance-connect` (IPv4), not the `...ipv6...` one. The server only has an IPv4 address.
- The AWS "0.0.0.0/0" warning on HTTP/HTTPS is expected for a public website. It would only be a problem on SSH.
- After `apt upgrade`, the message *"Pending kernel upgrade"* means a reboot is needed: `sudo reboot`, wait ~1 minute, then Connect again. The browser terminal disconnects during the reboot; that's normal.
- Menu options under **Instance state** are grey until you tick the instance's checkbox.
- To pause the project: tick the instance → Instance state → **Stop** (never *Terminate*, which deletes it). To continue: **Start**, wait for *3/3 checks passed*, then **Connect** → EC2 Instance Connect → user `ubuntu`.
- `npm ci` printed *deprecated* warnings and *14 vulnerabilities*. These come from older library versions (e.g. multer 1.x). The install still worked. Do **not** run `npm audit fix --force` on the server: it can jump to new major versions and break the app. Fix later on the laptop (e.g. upgrade multer to 2.x), test, push, then `git pull` on the server.
- Ignore the *New major version of npm available* notice for now; the npm that came with Node 22 is fine.
- Every new Connect starts in the home folder (`~`). Before working on the backend, run `cd ~/FOREVER-EC2/backend`. The prompt shows where you are: `ubuntu@ip-...:~$` = home, `ubuntu@ip-...:~/FOREVER-EC2/backend$` = backend folder. Running `cp .env.example .env` in the home folder fails with *cannot stat '.env.example'*.
- The `.env` paste was first run in the home folder (prompt `~$`), so the file landed in `/home/ubuntu/.env` instead of `backend/`. Fixed with `mv ~/.env ~/FOREVER-EC2/backend/.env`. The backend only reads the `.env` in its own folder.
- The chat app hides anything that looks like a secret key (e.g. `sk_test_…`) and replaces it with dots `••••` when copied. Copying such a key out of the chat pastes the dots. Copy secret keys **directly from the source** (Render's copy button) and paste them in `nano`. Check with `grep -c '•' .env` (must print `0`).
- `pm2 start ecosystem.config.cjs` from the home folder fails with *File ecosystem.config.cjs not found*. Use the full path `~/FOREVER-EC2/backend/ecosystem.config.cjs`.
- `ln -s` run a second time says *Already exists*; because of `&&`, the part after it is then skipped. Check with `ls -l /etc/nginx/sites-enabled/` (should show only `forever-api -> /etc/nginx/sites-available/forever-api`).
- `/api/product/list` also sends each product's chatbot `embedding` (hundreds of numbers per product), which makes the response large and slower on both Render and EC2. Possible later improvement (in both repos, to keep the demo fair): `productModel.find({}).select('-embedding')` in `listProducts`.
- DuckDNS message *"error: ip address … was already 13.207.220.194 not updated"* is not a real error: it means the IP was already correct.
- The DuckDNS **token** works like a password for the DuckDNS account. Don't share it; if it leaks, regenerate it on duckdns.org.
- Running `certbot --nginx -d …` a second time asks *"1: Attempt to reinstall this existing certificate / 2: Renew & replace"*. Choose **1** (reinstall). Option 2 asks Let's Encrypt for a new one, and they limit how many you can get per week.
- Paths: `~/FOREVER-EC2/...` = inside the home folder; `/FOREVER-EC2/...` (no `~`) = at the top of the whole disk, which doesn't exist → *No such file or directory*. From inside `~/FOREVER-EC2`, the short form `deploy/build-frontends.sh` works.
- In the new MongoDB Atlas layout, *Network Access* is under **SECURITY → Database & Network Access → IP Access List** (left menu).
- Don't copy Render's `REDIS_URL` (`redis://red-…:6379`): it is Render's *internal* Redis address and can't be reached from AWS. Leave `REDIS_URL` empty (the app then skips caching and reads from MongoDB), or install Redis on the EC2 server later and use `redis://127.0.0.1:6379`.
- Secrets were shared in screenshots/chat while setting up `.env`. Once the AWS version works, create new keys (MongoDB password, Gmail app password, Brevo, Gemini, Groq, Cloudinary, Stripe/Razorpay test keys, a long random `JWT_SECRET`, a stronger admin password) and update them on both Render and EC2.
- Release the Elastic IP if the instance is ever deleted, otherwise it keeps costing money (about US$3–4/month).

## Project layout

- `frontend` - customer website (React + Vite)
- `admin` - admin panel (React + Vite)
- `backend` - API server (Express + MongoDB)

## Running locally

1. Backend
   ```bash
   cd backend
   npm install
   cp .env.example .env   # then fill in the values
   npm run server
   ```
2. Frontend and admin: in each folder create a `.env` with `VITE_BACKEND_URL=http://localhost:4000` (the frontend also needs `VITE_RAZORPAY_KEY_ID`), then run `npm install` and `npm run dev`.

## Email setup (required for login)

Every login sends a verification code by email. Without email settings, login shows *"Email service is not configured"*.

### Option 1: Brevo (use this on Render's free plan)

Render's free plan blocks normal email sending (SMTP ports 25, 465 and 587), so Gmail settings time out there. Brevo sends over normal HTTPS instead and has a free plan.

1. Sign up at [brevo.com](https://www.brevo.com).
2. Go to **Senders, Domains & Dedicated IPs -> Senders**, add the address the codes should come from (your Gmail is fine) and click the link Brevo emails you to verify it.
3. Go to **SMTP & API -> API Keys**, create a key and copy it (it starts with `xkeysib-`).
4. Set these on the backend (Render: your service -> **Environment**; locally: `backend/.env`):
   ```
   BREVO_API_KEY=xkeysib-...
   EMAIL_FROM=Forever <the.address.you.verified@gmail.com>
   ```

### Option 2: Gmail SMTP (local or paid hosting)

1. Turn on 2-Step Verification for the Gmail account that will send the codes.
2. Open Google Account -> Security -> **App passwords** and create one. Copy the 16 character password.
3. Put these in `backend/.env`:
   ```
   SMTP_HOST=smtp.gmail.com
   SMTP_PORT=587
   SMTP_USER=your.address@gmail.com
   SMTP_PASS=the 16 character app password
   ```

If `BREVO_API_KEY` is set it is used, otherwise SMTP.

### Check the settings

The address at the end is optional and receives a test mail:
```bash
cd backend
npm run check-email -- your.address@gmail.com
```

### On Render

Add the variables under your backend service -> **Environment** and save. Render restarts the service with the new values (if it doesn't, use **Manual Deploy -> Deploy latest commit**).

## Tests

```bash
cd backend
npm test
```

The tests start a throwaway in-memory MongoDB (downloaded on the first run) and never touch your real database or send real email.
