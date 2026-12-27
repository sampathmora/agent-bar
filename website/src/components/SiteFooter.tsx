export function SiteFooter() {
  return (
    <footer className="border-t border-white/8">
      <div className="mx-auto flex w-full max-w-6xl flex-col gap-4 px-5 py-10 text-sm text-zinc-400 sm:flex-row sm:items-center sm:justify-between">
        <p>Lookout is a native macOS menu bar app. Requires macOS 14 Sonoma or later.</p>
        <div className="flex flex-wrap gap-5">
          <a
            href="https://github.com/sampathmora/agent-bar"
            className="transition hover:text-white"
          >
            GitHub
          </a>
          <a
            href="https://sampathmora.vercel.app"
            className="transition hover:text-white"
          >
            Sampath Mora
          </a>
        </div>
      </div>
    </footer>
  );
}
