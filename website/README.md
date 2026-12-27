# Lookout website

Showcase site for [Lookout](https://github.com/sampathmora/agent-bar), the native macOS menu bar app for Claude Code, Codex, and GitHub Copilot CLI.

## Local development

```bash
cd website
npm install
npm run dev
```

Open [http://localhost:3000](http://localhost:3000).

```bash
npm run lint
npm run build
```

## Deploy on Vercel

1. Import `sampathmora/agent-bar` into Vercel.
2. Set **Root Directory** to `website`.
3. Keep the default Next.js build settings (`npm run build`).
4. Deploy.

The site is a static marketing page plus a client-side Demo Mode simulation. It does not talk to a local Lookout install.
