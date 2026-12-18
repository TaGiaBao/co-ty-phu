import { mkdir, writeFile } from "node:fs/promises";
import { Room, type Client } from "colyseus";
import { StateView } from "@colyseus/schema";
import { BEACH_LEVEL_NAMES, BOARD, LEVEL_NAMES, RULES } from "../data/board.ts";
import { ITEMS } from "../data/items.ts";
import { WEATHER_NAMES } from "../data/weather.ts";
import { GameEngine } from "../game/engine.ts";
import { botStep, BOT_NAMES } from "../game/bot.ts";
import { cryptoRng } from "../game/rng.ts";
import { CHARACTERS, type ActionResult, type CharacterId, type GameEvent, type Phase, type Rng } from "../game/types.ts";
import { GameState, PlayerSchema, TileSchema } from "./GameState.ts";

/** Thời gian client diễn một loạt sự kiện: lăn xúc xắc, quân nhảy từng ô, lật thẻ (khớp client/scripts/board.gd, main.gd) */
export function animationMs(events: GameEvent[]): number {
  const hops = (n: number) => n * Math.min(280, Math.max(170, 300 - n * 12)) * 1.25;
  let ms = 0;
  for (const ev of events) {
    if (ev.type === "dice_result") ms += (ev.payload.d1 > 0 ? 1_000 : 100) + hops(ev.payload.pathTiles.length);
    else if (ev.type === "move") ms += ev.payload.teleport ? 500 : hops(ev.payload.pathTiles.length);
    else if (ev.type === "card_drawn") ms += 3_000;
  }
  return Math.round(ms);
}

type Delayed = ReturnType<Room["clock"]["setTimeout"]>;

export interface GameRoomOptions {
  code?: string;
  name?: string;
  character?: string;
  color?: string;
}

/** Thông số thời gian — test có thể ghi đè để chạy nhanh */
export const ROOM_CONFIG = {
  /** Thời gian chờ mỗi pha của người thật (ms) trước khi server tự xử lý */
  phaseTimeout: { AWAIT_ROLL: 25_000, ACTION: 30_000, LIQUIDATE: 45_000 } as Partial<Record<Phase, number>>,
  /** Bot "nghĩ" bao lâu trước mỗi bước, tính từ lúc quân đã đi xong và thẻ đã lật xong (xem animationMs) */
  botDelay: { AWAIT_ROLL: 1_600, ACTION: 1_200, LIQUIDATE: 900 } as Partial<Record<Phase, number>>,
  /** Hệ số thời gian chờ hoạt cảnh (test đặt 0 để chạy nhanh) */
  animScale: 1,
  reconnectSeconds: 30,
  rng: cryptoRng as Rng,
  maxRounds: RULES.maxRounds,
  auditDir: "data/matches",
};

export class GameRoom extends Room<{ state: GameState; metadata: { code: string } }> {
  maxClients = 4;
  maxMessagesPerSecond = 20;

  engine!: GameEngine;
  hostId = "";
  private timer?: Delayed;
  private timerVersion = -1;
  private botSeq = 0;
  /** Thời điểm client diễn xong mọi thứ đã phát — trước đó Bot không đi tiếp, đồng hồ người chơi chưa chạy */
  private busyUntil = 0;
  private persisted = false;

  onCreate(options: GameRoomOptions = {}) {
    this.engine = new GameEngine({ rng: ROOM_CONFIG.rng, maxRounds: ROOM_CONFIG.maxRounds });
    this.state = new GameState();
    this.state.weather.type = "NONE";
    for (let i = 0; i < BOARD.length; i++) this.state.tiles.push(new TileSchema());
    void this.setMetadata({ code: String(options.code ?? "").slice(0, 12).toUpperCase() });

    // ---------- Phòng chờ ----------
    this.onMessage("add_bot", (client) => this.hostOnly(client, () => {
      if (this.engine.players.length >= 4) return { ok: false, reason: "Phòng đã đủ 4 người" };
      const id = `bot_${++this.botSeq}`;
      const used = new Set(this.engine.players.map((p) => p.character));
      const character = CHARACTERS.find((c) => !used.has(c)) ?? "ANH_NAM";
      return this.engine.addPlayer(id, BOT_NAMES[(this.botSeq - 1) % BOT_NAMES.length], character, true);
    }));
    this.onMessage("remove_bot", (client) => this.hostOnly(client, () => {
      const bot = [...this.engine.players].reverse().find((p) => p.isBot);
      if (!bot) return { ok: false, reason: "Không có Bot" };
      this.engine.removePlayer(bot.id);
      return { ok: true };
    }));
    this.onMessage("set_color", (client, msg: any) => this.act(client, () => this.engine.setColor(client.sessionId, String(msg?.color ?? ""))));
    this.onMessage("set_character", (client, msg: any) => this.act(client, () => {
      const c = String(msg?.character ?? "");
      if (!(CHARACTERS as readonly string[]).includes(c)) return { ok: false, reason: "Nhân vật không hợp lệ" };
      return this.engine.setCharacter(client.sessionId, c as CharacterId);
    }));
    this.onMessage("start_game", (client) => this.hostOnly(client, () => this.engine.start()));

    // ---------- Trong ván ----------
    this.onMessage("roll_dice", (client, msg: any) =>
      this.act(client, () => this.engine.roll(client.sessionId, { useItem: msg?.useItem, targetTile: num(msg?.targetTile) })));
    this.onMessage("property_action", (client, msg: any) => this.act(client, () => {
      const id = client.sessionId;
      const tile = num(msg?.tileId) ?? -1;
      switch (msg?.action) {
        case "BUY": return this.engine.buy(id, num(msg?.level) ?? 0);
        case "SKIP_BUY": return this.engine.skipBuy(id);
        case "TAKEOVER": return this.engine.takeover(id);
        case "UPGRADE": {
          const target = num(msg?.targetLevel);
          return target !== undefined ? this.engine.upgradeTo(id, tile, target) : this.engine.upgrade(id, tile);
        }
        case "FESTIVAL": return this.engine.festival(id, tile);
        case "SELL_HOUSE": return this.engine.sellHouse(id, tile);
        case "MORTGAGE": return this.engine.mortgage(id, tile);
        case "UNMORTGAGE": return this.engine.unmortgage(id, tile);
        default: return { ok: false, reason: "Hành động không hợp lệ" };
      }
    }));
    this.onMessage("use_item", (client, msg: any) =>
      this.act(client, () => this.engine.useItem(client.sessionId, String(msg?.itemId ?? ""), num(msg?.targetTile))));
    this.onMessage("travel", (client, msg: any) =>
      this.act(client, () => this.engine.travel(client.sessionId, num(msg?.targetTile) ?? -1)));
    this.onMessage("pay_bail", (client) => this.act(client, () => this.engine.payBail(client.sessionId)));
    this.onMessage("end_turn", (client) => this.act(client, () => this.engine.endTurn(client.sessionId)));
    this.onMessage("declare_bankrupt", (client) => this.act(client, () => this.engine.declareBankrupt(client.sessionId)));
    this.onMessage("chat", (client, msg: any) => {
      const p = this.engine.player(client.sessionId);
      const text = String(msg?.text ?? "").slice(0, 120).trim();
      if (p && text) this.broadcast("chat", { playerId: p.id, name: p.name, text });
    });
    this.onMessage("ping", (client) => client.send("pong", { t: Date.now() }));
    // Client vừa nạp xong scene: yêu cầu gửi lại board + snapshot
    this.onMessage("sync", (client) => {
      this.sendBoard(client);
      this.sendSnapshot(client);
    });
  }

  onJoin(client: Client, options: GameRoomOptions = {}) {
    const name = String(options.name ?? "").replace(/[<>]/g, "").trim().slice(0, 16) || `Người chơi ${this.engine.players.length + 1}`;
    // Nhân vật được trùng; màu thì không (engine tự đổi sang màu trống nếu đã có người chọn)
    const character = (CHARACTERS as readonly string[]).includes(String(options.character)) ? (options.character as CharacterId) : "ANH_NAM";
    const r = this.engine.addPlayer(client.sessionId, name, character, false, String(options.color ?? ""));
    if (!r.ok) throw new Error(r.reason);
    if (!this.hostId) this.hostId = client.sessionId;
    client.view = new StateView();
    this.sendBoard(client);
    this.flush();
  }

  onDrop(client: Client) {
    const p = this.engine.player(client.sessionId);
    if (p) p.connected = false;
    this.flush();
    try {
      this.allowReconnection(client, ROOM_CONFIG.reconnectSeconds);
    } catch {
      // Room đang dispose (tắt server) — bỏ qua
    }
  }

  onReconnect(client: Client) {
    const p = this.engine.player(client.sessionId);
    if (p) {
      p.connected = true;
      p.isAutoPilot = false;
    }
    if (!client.view) client.view = new StateView();
    const ps = this.state.players.get(client.sessionId);
    if (ps) client.view.add(ps);
    this.sendBoard(client);
    this.flush();
  }

  onLeave(client: Client) {
    const id = client.sessionId;
    if (this.engine.phase === "WAITING") {
      this.engine.removePlayer(id);
      this.state.players.delete(id);
      if (this.hostId === id) this.hostId = this.engine.players.find((p) => !p.isBot)?.id ?? "";
    } else {
      // Rời hẳn giữa ván → Bot đánh thay (isAutoPilot)
      const p = this.engine.player(id);
      if (p) {
        p.connected = false;
        this.engine.setAutoPilot(id, true);
      }
    }
    this.flush();
  }

  onDispose() {
    this.timer?.clear();
  }

  // ================= Nội bộ =================
  private hostOnly(client: Client, fn: () => ActionResult) {
    if (client.sessionId !== this.hostId) return this.reply(client, { ok: false, reason: "Chỉ chủ phòng mới làm được" });
    if (this.engine.phase !== "WAITING") return this.reply(client, { ok: false, reason: "Ván đã bắt đầu" });
    this.reply(client, fn());
    this.flush();
  }

  /** Lớp 2 — xác thực ngữ cảnh: engine kiểm tra client.sessionId === currentTurn cho mọi hành động */
  private act(client: Client, fn: () => ActionResult) {
    const before = this.engine.version;
    const r = fn();
    this.reply(client, r);
    if (this.engine.version !== before) this.flush();
  }

  private reply(client: Client, r: ActionResult) {
    client.send("action_result", { ok: r.ok, reason: r.reason ?? "" });
  }

  private sendBoard(client: Client) {
    client.send("board", {
      tiles: BOARD,
      items: Object.values(ITEMS),
      levelNames: LEVEL_NAMES,
      beachLevelNames: BEACH_LEVEL_NAMES,
      weatherNames: WEATHER_NAMES,
      rules: { bail: RULES.bail, goSalary: RULES.goSalary, startMoney: RULES.startMoney, takeoverRate: RULES.takeoverRate, landmarkCostMult: RULES.landmarkCostMult, seatBonus: RULES.seatBonus, maxRounds: RULES.maxRounds },
    });
  }

  private sendSnapshot(client: Client) {
    client.send("snapshot", {
      ...this.engine.snapshot(client.sessionId),
      you: client.sessionId,
      hostId: this.hostId,
      roomCode: this.metadata?.code ?? "",
      roomId: this.roomId,
      turnDeadline: this.state.turnDeadline,
      serverTime: Date.now(),
    });
  }

  /** Phát sự kiện → đồng bộ Schema → gửi snapshot riêng từng client → đặt đồng hồ lượt */
  flush() {
    const events = this.engine.drainEvents();
    for (const ev of events) this.broadcast(ev.type, ev.payload);
    this.busyUntil = Math.max(this.busyUntil, Date.now()) + animationMs(events) * ROOM_CONFIG.animScale;
    this.scheduleNext();
    this.syncSchema();
    for (const client of this.clients) this.sendSnapshot(client);
    if (this.engine.phase !== "WAITING" && !this.locked) void this.lock();
    if (this.engine.phase === "WAITING") {
      if (this.engine.players.length >= 4 && !this.locked) void this.lock();
      else if (this.engine.players.length < 4 && this.locked) void this.unlock();
    }
    if (this.engine.phase === "GAME_OVER" && !this.persisted) {
      this.persisted = true;
      void this.persistMatch();
    }
  }

  private scheduleNext() {
    const e = this.engine;
    if (this.timerVersion === e.version && this.timer?.active) return;
    this.timer?.clear();
    this.timer = undefined;
    this.timerVersion = e.version;
    this.state.turnDeadline = 0;
    const p = e.current;
    const phase = e.phase;
    if (!p || !["AWAIT_ROLL", "ACTION", "LIQUIDATE"].includes(phase)) return;

    const auto = p.isBot || p.isAutoPilot;
    const think = auto ? ROOM_CONFIG.botDelay[phase] ?? 1000 : ROOM_CONFIG.phaseTimeout[phase] ?? 30_000;
    const delay = think + Math.max(0, this.busyUntil - Date.now());
    if (!auto) this.state.turnDeadline = Date.now() + delay;
    this.timer = this.clock.setTimeout(() => {
      const did = botStep(e, auto ? "bot" : "timeout");
      if (!did && e.phase === "ACTION" && e.current) e.endTurn(e.current.id);
      if (!did && !auto) this.broadcast("toast", { text: `${p.name} hết giờ`, kind: "info" });
      this.timerVersion = -1;
      this.flush();
    }, delay);
  }

  private syncSchema() {
    const s = this.state;
    const e = this.engine;
    s.phase = e.phase;
    s.currentTurn = e.current?.id ?? "";
    s.round = e.round;
    s.weather.type = e.weather.type;
    s.weather.remainingRounds = e.weather.rounds;
    for (const p of e.players) {
      let ps = s.players.get(p.id);
      if (!ps) {
        ps = new PlayerSchema();
        s.players.set(p.id, ps);
        this.clients.find((c) => c.sessionId === p.id)?.view?.add(ps);
      }
      ps.name = p.name;
      ps.character = p.character;
      ps.money = p.money;
      ps.tileIndex = p.tileIndex;
      ps.inJail = p.inJail;
      ps.jailTurns = p.jailTurns;
      ps.isBankrupt = p.isBankrupt;
      ps.isAutoPilot = p.isAutoPilot;
      ps.connected = p.connected;
      ps.moodAnim = p.mood;
      if (ps.items.join(",") !== p.items.join(",")) {
        ps.items.clear();
        for (const it of p.items) ps.items.push(it);
      }
    }
    for (const id of [...s.players.keys()]) if (!e.player(id)) s.players.delete(id);
    e.tiles.forEach((t, i) => {
      const ts = s.tiles[i];
      ts.owner = t.owner ?? "";
      ts.level = t.level;
      ts.mortgaged = t.mortgaged;
      ts.hasBarrier = t.hasBarrier;
      ts.marketRounds = t.marketRounds;
    });
  }

  /** Audit log ván đấu (giai đoạn 2: ghi vào PostgreSQL qua Drizzle) */
  private async persistMatch() {
    const e = this.engine;
    const record = {
      roomId: this.roomId,
      endedAt: new Date().toISOString(),
      rounds: e.round,
      winnerId: e.winnerId,
      ranking: e.ranking.map((id) => ({ id, name: e.player(id)?.name, netWorth: e.player(id) ? e.netWorth(e.player(id)!) : 0 })),
      dice: e.diceHistory,
      logs: e.logs,
    };
    try {
      await mkdir(ROOM_CONFIG.auditDir, { recursive: true });
      await writeFile(`${ROOM_CONFIG.auditDir}/${this.roomId}.json`, JSON.stringify(record, null, 2), "utf8");
    } catch (err) {
      console.error("Không ghi được audit log:", err);
    }
  }
}

function num(v: unknown): number | undefined {
  const n = typeof v === "number" ? v : typeof v === "string" && v !== "" ? Number(v) : NaN;
  return Number.isFinite(n) ? n : undefined;
}
