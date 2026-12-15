import { defineRoom, defineServer } from "colyseus";
import { GameRoom } from "./rooms/GameRoom.ts";
import { existsSync, statSync, createReadStream } from "node:fs";
import { join, extname, normalize, dirname } from "node:path";
import { fileURLToPath } from "node:url";

// Bản web của game (Godot xuất ra server/public) do chính server này phục vụ
const PUBLIC_DIR = join(dirname(fileURLToPath(import.meta.url)), "..", "public");
const MIME: Record<string, string> = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".wasm": "application/wasm",
  ".pck": "application/octet-stream", ".png": "image/png", ".svg": "image/svg+xml",
  ".ico": "image/x-icon", ".json": "application/json", ".webmanifest": "application/manifest+json",
};

function serveStatic(req: any, res: any, next: any) {
  if (req.method !== "GET" && req.method !== "HEAD") return next();
  const urlPath = decodeURIComponent(String(req.path ?? "/"));
  const rel = normalize(urlPath === "/" ? "/index.html" : urlPath).replace(/^([\\/])+/, "");
  if (rel.startsWith("..")) return next();
  const file = join(PUBLIC_DIR, rel);
  if (!existsSync(file) || !statSync(file).isFile()) return next();
  res.setHeader("Content-Type", MIME[extname(file).toLowerCase()] ?? "application/octet-stream");
  res.setHeader("Cache-Control", rel.endsWith(".html") ? "no-cache" : "public, max-age=3600");
  createReadStream(file).pipe(res);
}

export function createServer() {
  return defineServer({
    rooms: {
      // Phòng riêng: cùng "code" sẽ vào cùng phòng; đấu nhanh dùng code rỗng
      game: defineRoom(GameRoom).filterBy(["code"]),
    },
    express: (app) => {
      app.get("/health", (_req: any, res: any) => {
        res.json({ ok: true, time: Date.now() });
      });
      app.use(serveStatic);
    },
  });
}
