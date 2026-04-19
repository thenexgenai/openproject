# White-Label Rebranding Guide

This guide documents how to rebrand this fork of OpenProject into your own product in a way that:
1. **Complies with GPL-3.0** (keeps license headers, publishes modifications)
2. **Respects the OpenProject trademark** (removes all OpenProject names, logos, marks from user-facing surfaces)
3. **Stays maintainable** — keeps you able to pull upstream updates without constant merge conflicts

## ⚖️ Legal ground rules

| Must do | Must NOT do |
|---|---|
| Keep `LICENSE` (GPL-3.0) file intact | Change or remove the GPL license |
| Keep `COPYRIGHT` attribution to OpenProject GmbH / ChiliProject | Claim original authorship |
| Add your own copyright line for your modifications | Remove original GPL header comments from files |
| Remove OpenProject **trademarks** (name, logo, wordmark) from all user-facing output | Ship binaries/containers still showing "OpenProject" to customers |
| Publish your modified source to any customer you distribute binaries to | Sell as closed-source (if distributing) |
| Add a `NOTICE.md` stating your modifications | — |

> **SaaS note:** If you only ever host it (never ship binaries or source to customers), GPL-3.0's copyleft distribution triggers do not fire — but the **trademark** obligation still applies the moment real users see the product.

---

## 🎯 Strategy: Runtime branding, not codebase find-and-replace

A naive `sed` over 39,000+ "OpenProject" references across 11,500+ files would:
- Break tests, API identifiers, class names, database migrations, Ruby module names (`OpenProject::...`)
- Create permanent merge hell with upstream
- Miss dozens of edge cases (OIDC client IDs, cookie names, package names)

**Instead, we separate two things:**

### Layer 1 — Internal code identifiers (LEAVE ALONE)
The Ruby module namespace `OpenProject::`, the gem name `openproject-*`, the class `OpenProject::Application`, the file `open_project/*.rb` — **keep these unchanged**. They are not user-visible. Renaming them breaks everything and gains nothing legally (trademark law cares about consumer confusion, not internal class names).

### Layer 2 — User-visible branding (REPLACE)
This is what your customers see. It's controlled from a small number of places:

| What users see | Where it's controlled |
|---|---|
| App title in browser tab, emails, headers | Admin UI → Settings → General → **Application title** |
| Logo (header, login page) | Admin UI → Design → **Custom Styles** → upload logo |
| Favicon | Admin UI → Design → **Custom Styles** → upload favicon |
| Touch icon (mobile) | Admin UI → Design → **Custom Styles** → upload touch icon |
| Primary brand color + theme | Admin UI → Design → **Custom Styles** → color picker |
| Login page background | Admin UI → Design → **Custom Styles** |
| PDF export logo | Admin UI → Design → **Custom Styles** |
| Welcome block on homepage | Admin UI → Settings → **Welcome block** |
| "Powered by" footer text | i18n override (see below) |
| HTML `<title>` suffix | Application title setting |
| Email "From" name | Settings → Emails → Email sender |
| Meta description / SEO | Template override |

**This is OpenProject's intended white-label path** — their Enterprise edition uses the exact same mechanism.

---

## 🛠️ Implementation checklist

### Step 1 — Brand decisions (do this first)
- [ ] Product name: `_______________________`
- [ ] Short/handle: `_______________________` (for URLs, package names in your new code only)
- [ ] Primary color (hex): `#_______`
- [ ] Logo (SVG preferred, 256×64 landscape + 64×64 square)
- [ ] Favicon (32×32 ICO + 192×192 PNG)
- [ ] Domain: `_______________________`
- [ ] Support email: `_______________________`

### Step 2 — Replace brand assets in the repo (for unauthenticated pages only)
The admin UI controls branding **after** a user logs in. But the login page and some cached assets need file-level replacement. Replace these files (keep same filename + dimensions):

```
app/assets/images/logo_openproject.png        → your logo (240×42)
app/assets/images/logo_openproject_narrow.svg → your narrow logo
app/assets/images/logo_openproject_white_big.png → your logo for dark bg
app/assets/images/icon_logo.svg               → your icon
app/assets/images/icon_logo_white.svg         → your white icon
app/assets/images/favicon.ico                 → your favicon
public/favicon.ico                            → your favicon (duplicate)
docker/prod/logo.png                          → your logo for Docker image
```

> Keep the original filenames. Don't rename them — it avoids touching dozens of `.erb` templates that reference them by path.

### Step 3 — Override i18n strings for user-visible copy
Create `config/locales/en.brand.yml` (loaded automatically by Rails):

```yaml
en:
  label_openproject: "YourBrand"
  text_powered_by: "Powered by YourBrand"
  # Add any other user-facing strings that mention OpenProject
```

Rails will override the defaults in `config/locales/en.yml` with these. Inspect what needs override by searching:
```bash
grep -rn "OpenProject" config/locales/en.yml | head -30
```

### Step 4 — Override templates that hardcode the name
A few ERB templates hardcode "OpenProject" outside i18n. Audit with:
```bash
grep -rn "OpenProject" app/views/ --include="*.erb"
```
Override only the ones that render on user-facing pages (login, emails, PDFs). Keep changes in a dedicated directory like `app/views/branding_overrides/` so they are easy to re-apply after upstream merges.

### Step 5 — Configure via environment variables / seed data
On first boot, set these so the admin UI is pre-configured:

```bash
OPENPROJECT_APP__TITLE="YourBrand"
OPENPROJECT_WELCOME__TITLE="Welcome to YourBrand"
OPENPROJECT_WELCOME__TEXT="Your project HQ."
OPENPROJECT_MAIL__FROM="no-reply@yourbrand.com"
OPENPROJECT_HOST__NAME="app.yourbrand.com"
OPENPROJECT_HTTPS=true
```

(OpenProject maps any setting in `config/constants/settings/definition.rb` to an `OPENPROJECT_*` env var.)

### Step 6 — Post-deploy UI setup (one-time, per environment)
After booting with the new assets + env vars:
1. Log in as admin
2. **Administration → Design** → upload logo, favicon, touch icon, set primary color
3. **Administration → Settings → General** → confirm app title
4. Take a DB dump of `custom_styles` table so you can re-seed future environments

### Step 7 — Remove OpenProject trademarks from docs
- Replace `README.md` with your own product README
- Replace `GitHub-tab-new.png` marketing image
- Scrub `docs/` or exclude it from your customer-facing deliverable

### Step 8 — Disable upstream analytics / telemetry
```bash
OPENPROJECT_ENTERPRISE__TRIAL__CREATION__HOST="" 
# Check config/constants/settings/definition.rb for any "phone home" settings
```

---

## 🔄 Keeping current with upstream

Because we did NOT rename internal namespaces, `git merge upstream/dev` will work cleanly for 95% of commits. Conflicts will concentrate in:
- `app/assets/images/*logo*` — always accept **yours**
- `config/locales/en.brand.yml` — yours, not theirs
- Files in `app/views/branding_overrides/` — yours
- `README.md`, `NOTICE.md` — yours

Recommended rhythm:
```bash
git fetch upstream
git checkout dev
git merge upstream/dev
# resolve the handful of branding conflicts → always prefer yours
git push origin dev
```

---

## 🚫 What NOT to do

- ❌ Do not `sed -i 's/OpenProject/YourBrand/g'` across the repo — you **will** break Ruby module resolution, test fixtures, and OIDC client IDs
- ❌ Do not rename the `OpenProject::` Ruby namespace — every gem, initializer, and migration depends on it
- ❌ Do not delete the `COPYRIGHT` file — GPL-3.0 requires attribution
- ❌ Do not remove GPL headers from source files — they must stay
- ❌ Do not mix in files from OpenProject's **Enterprise edition** (separate commercial license, not GPL)
- ❌ Do not imply your product is endorsed by or affiliated with OpenProject GmbH

---

## 📋 File-level change summary

After following this guide, your diff vs upstream should look roughly like:

```
 NOTICE.md                              (new, yours)
 WHITELABEL_GUIDE.md                    (new, this file)
 README.md                              (replaced with yours)
 app/assets/images/logo_openproject.png (replaced)
 app/assets/images/icon_logo.svg        (replaced)
 public/favicon.ico                     (replaced)
 docker/prod/logo.png                   (replaced)
 config/locales/en.brand.yml            (new)
 app/views/branding_overrides/*         (new, any template overrides)
 .env.example                           (updated with your defaults)
```

That's it. Maintainable, legally clean, and upgrade-friendly.
