import { BinocularsIcon } from "@/components/BinocularsIcon";

export function SiteHeader() {
  return (
    <header className="sticky top-0 z-40 border-b border-white/8 bg-[#07080c]/75 backdrop-blur-xl">
      <div className="mx-auto flex w-full max-w-6xl items-center justify-between gap-4 px-5 py-3.5">
        <a href="#top" className="flex items-center gap-2.5">
          <span className="grid h-8 w-8 place-items-center rounded-xl border border-white/10 bg-white/5 text-zinc-100">
            <BinocularsIcon className="h-4 w-4" filled />
          </span>
          <span className="text-sm font-semibold tracking-tight">Lookout</span>
        </a>
        <nav className="hidden items-center gap-6 text-sm text-zinc-400 md:flex">
          <a href="#demo" className="transition hover:text-white">
            Demo
          </a>
          <a href="#features" className="transition hover:text-white">
            Features
          </a>
          <a href="#architecture" className="transition hover:text-white">
            How it works
          </a>
          <a href="#quick-start" className="transition hover:text-white">
            Quick Start
          </a>
        </nav>
        <a
          href="https://github.com/sampathmora/agent-bar"
          className="rounded-full bg-white px-3.5 py-1.5 text-sm font-medium text-zinc-950 transition hover:bg-zinc-200"
        >
          GitHub
        </a>
      </div>
    </header>
  );
}
