# Linka Web

Linka web app — same Supabase backend as the Flutter app.
Users share one account across web and mobile.

## Pages

| File | URL | Description |
|------|-----|-------------|
| `login.html` | `/login.html` | Sign in / Sign up |
| `index.html` | `/` | Social feed, stories, posts |
| `marketplace.html` | `/marketplace.html` | Products, search, WhatsApp order |
| `realestate.html` | `/realestate.html` | Houses & land listings |
| `chat.html` | `/chat.html` | Real-time messaging |
| `profile.html` | `/profile.html` | Profile, orders, settings |

## Deployment

### Option 1 — Vercel (recommended, free)
```bash
npm i -g vercel
cd Linka-Web
vercel
```

### Option 2 — Netlify
Drag & drop `Linka-Web/` folder to [netlify.com/drop](https://netlify.com/drop)

### Option 3 — Supabase Storage (static hosting)
Upload all files to a public bucket and set index.html as the root.

## Supabase Auth Redirect
In Supabase Dashboard → Authentication → URL Configuration, add:
```
https://your-domain.com/login.html
```

## Tech Stack
- Vanilla HTML + CSS + JavaScript (ES modules)
- Supabase JS v2 (via esm.sh CDN — zero build step)
- Google Fonts (Inter)
- No React, no bundler, no build step — just open in browser
