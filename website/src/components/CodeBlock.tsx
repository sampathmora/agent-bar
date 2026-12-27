import { CopyButton } from "@/components/CopyButton";

export function CodeBlock({
  code,
  caption,
}: {
  code: string;
  caption?: string;
}) {
  return (
    <div className="overflow-hidden rounded-2xl border border-white/8 bg-black/40">
      <div className="flex items-center justify-between gap-3 border-b border-white/8 px-4 py-2">
        <p className="truncate font-mono text-[11px] uppercase tracking-[0.16em] text-zinc-500">
          {caption ?? "Terminal"}
        </p>
        <CopyButton text={code} />
      </div>
      <pre className="overflow-x-auto px-4 py-4 font-mono text-[13px] leading-6 text-zinc-100">
        <code>{code}</code>
      </pre>
    </div>
  );
}
