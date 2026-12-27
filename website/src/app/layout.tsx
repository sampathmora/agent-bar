import type { Metadata } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import "./globals.css";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

const title = "Lookout — Menu bar monitor for Claude Code, Codex, and Copilot CLI";
const description =
  "Lookout is a native SwiftUI macOS menu bar app that tracks running, waiting, and finished Claude Code, Codex, and GitHub Copilot CLI sessions, lets you approve or deny tool calls from one queue, and jumps back to the right terminal.";

function siteUrl() {
  if (process.env.VERCEL_PROJECT_PRODUCTION_URL) {
    return `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}`;
  }
  if (process.env.VERCEL_URL) {
    return `https://${process.env.VERCEL_URL}`;
  }
  return "http://localhost:3000";
}

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl()),
  title,
  description,
  applicationName: "Lookout",
  keywords: [
    "Lookout",
    "agent-bar",
    "macOS",
    "menu bar",
    "Claude Code",
    "Codex",
    "GitHub Copilot CLI",
    "SwiftUI",
  ],
  authors: [{ name: "Sampath Mora", url: "https://sampathmora.vercel.app" }],
  openGraph: {
    title,
    description,
    type: "website",
    locale: "en_US",
    siteName: "Lookout",
  },
  twitter: {
    card: "summary_large_image",
    title,
    description,
  },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html
      lang="en"
      className={`${geistSans.variable} ${geistMono.variable} h-full antialiased`}
    >
      <body className="min-h-full flex flex-col">{children}</body>
    </html>
  );
}
