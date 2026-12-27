import { ImageResponse } from "next/og";

export const alt = "Lookout — menu bar monitor for Claude Code, Codex, and Copilot CLI";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default function OpenGraphImage() {
  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          padding: 72,
          background: "#07080c",
          color: "#f4f1ea",
          fontFamily: "sans-serif",
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
          <div
            style={{
              width: 56,
              height: 56,
              borderRadius: 16,
              background: "#12141c",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              border: "1px solid rgba(255,255,255,0.08)",
              fontSize: 28,
            }}
          >
            ⌕
          </div>
          <div style={{ display: "flex", flexDirection: "column" }}>
            <div style={{ fontSize: 28, fontWeight: 650 }}>Lookout</div>
            <div style={{ fontSize: 18, color: "#a39e94" }}>agent-bar</div>
          </div>
        </div>
        <div style={{ display: "flex", flexDirection: "column", gap: 18 }}>
          <div style={{ fontSize: 58, fontWeight: 650, lineHeight: 1.1, maxWidth: 980 }}>
            Watch every coding agent from the macOS menu bar.
          </div>
          <div style={{ fontSize: 26, color: "#c8c2b6", maxWidth: 920 }}>
            Claude Code, Codex, and GitHub Copilot CLI — one approval queue, one jump back to the right terminal.
          </div>
        </div>
        <div style={{ display: "flex", gap: 18, fontSize: 20 }}>
          <span style={{ color: "#d97847" }}>Claude</span>
          <span style={{ color: "#299e8f" }}>Codex</span>
          <span style={{ color: "#736bdb" }}>Copilot</span>
        </div>
      </div>
    ),
    size,
  );
}
