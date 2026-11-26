#!/usr/bin/env node
// Rewrite overrides.selectionBg in a Claude Code theme JSON (stdin -> stdout).
//
// Claude Code only swaps the background of selected text and keeps each
// cell's foreground, so a scheme's selection.background (designed for a
// reversed selection.foreground) can be unreadable against `text`. Mix the
// accent colour into the background until `text` reaches MIN_CONTRAST.
// Schemes whose selectionBg already reaches MIN_CONTRAST are left alone.
//
// Usage: node theme.js | node claude-selection.mjs [--report]

import { readFileSync } from "node:fs";

const MIN_CONTRAST = 3.0;
const START = { dark: 0.3, light: 0.25 };
const MAX_MIX = 0.5;
const STEP = 0.025;

const hexToRgb = (hex) => {
  const h = hex.replace("#", "");
  return [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16));
};
const rgbToHex = (rgb) =>
  "#" + rgb.map((c) => Math.round(c).toString(16).padStart(2, "0")).join("");
const mix = (a, b, t) => a.map((c, i) => c * (1 - t) + b[i] * t);
const luminance = (rgb) => {
  const [r, g, b] = rgb.map((c) => {
    const s = c / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const contrast = (a, b) => {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
};

const theme = JSON.parse(readFileSync(0, "utf8"));
const o = theme.overrides ?? {};
const isHex = (v) => typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v);

const readable =
  isHex(o.selectionBg) &&
  isHex(o.text) &&
  contrast(hexToRgb(o.text), hexToRgb(o.selectionBg)) >= MIN_CONTRAST;

if (!readable && [o.text, o.claude, o.clawd_background].every(isHex)) {
  const text = hexToRgb(o.text);
  const accent = hexToRgb(o.claude);
  // clawd_background is the template's base00 (the editor background).
  const bg = hexToRgb(o.clawd_background);
  const old = o.selectionBg;

  let t = theme.base === "light" ? START.light : START.dark;
  let sel = mix(bg, accent, t);
  while (contrast(text, sel) < MIN_CONTRAST && t < MAX_MIX) {
    t = Math.min(MAX_MIX, t + STEP);
    sel = mix(bg, accent, t);
  }
  o.selectionBg = rgbToHex(sel);

  if (process.argv.includes("--report")) {
    const fmt = (hex) =>
      `${hex} (${contrast(text, hexToRgb(hex)).toFixed(2)}:1 vs text ${o.text})`;
    process.stderr.write(
      `${theme.name}: selectionBg ${isHex(old) ? fmt(old) : old} -> ` +
        `${fmt(o.selectionBg)}, mix ${t.toFixed(3)}\n`,
    );
  }
}

process.stdout.write(JSON.stringify(theme, null, 2) + "\n");
