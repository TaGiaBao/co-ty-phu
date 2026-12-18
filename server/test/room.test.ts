import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { Client, type Room } from "@colyseus/sdk";
import { createServer } from "../src/app.ts";
import { animationMs, ROOM_CONFIG } from "../src/rooms/GameRoom.ts";

const PORT = 2599;
let server: ReturnType<typeof createServer>;

beforeAll(async () => {
  ROOM_CONFIG.botDelay = { AWAIT_ROLL: 5, ACTION: 5, LIQUIDATE: 5 };
  ROOM_CONFIG.phaseTimeout = { AWAIT_ROLL: 300, ACTION: 300, LIQUIDATE: 300 };
  ROOM_CONFIG.animScale = 0;
  ROOM_CONFIG.auditDir = "data/test-matches";
  ROOM_CONFIG.maxRounds = 12;
  server = createServer();
  await server.listen(PORT);
});

afterAll(async () => {
  await server.gracefullyShutdown(false);
});

function waitFor<T = any>(room: Room, type: string, pred: (m: T) => boolean = () => true, ms = 5000): Promise<T> {
  return new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error(`timeout chờ ${type}`)), ms);
    const off = room.onMessage(type, (m: T) => {
      if (pred(m)) {
        clearTimeout(t);
        off?.();
        resolve(m);
      }
    });
  });
}

/** SDK cảnh báo nếu message không có handler — đăng ký no-op cho các loại không quan tâm */
function quiet(room: Room) {
  for (const t of ["board", "snapshot", "action_result", "dice_result", "card_drawn", "move", "toast", "game_over", "chat"]) room.onMessage(t, () => {});
}

describe("GameRoom qua WebSocket", () => {
  it("join, nhận board + snapshot, host thêm bot và bắt đầu", async () => {
    const client = new Client(`ws://localhost:${PORT}`);
    const room = await client.joinOrCreate("game", { name: "Tèo Grab", character: "GRAB", code: "T1" });
    quiet(room);
    const snap = await waitFor<any>(room, "snapshot", (s) => s.players.length === 1);
    expect(snap.you).toBe(room.sessionId);
    expect(snap.hostId).toBe(room.sessionId);
    expect(snap.players[0]).toMatchObject({ name: "Tèo Grab", character: "GRAB" });
    expect(snap.myItems).toEqual([]);

    room.send("add_bot");
    await waitFor<any>(room, "snapshot", (s) => s.players.length === 2);
    room.send("start_game");
    const started = await waitFor<any>(room, "snapshot", (s) => s.phase === "AWAIT_ROLL");
    expect(started.currentTurn).toBe(room.sessionId);
    expect(started.myItems.length).toBe(2);
    expect(started.turnDeadline).toBeGreaterThan(Date.now());

    // Schema delta: state đồng bộ, vật phẩm bí mật chỉ thấy của mình qua StateView
    await new Promise((r) => setTimeout(r, 100));
    const me = room.state.players.get(room.sessionId);
    expect(me.items.length).toBe(2);
    const bot = room.state.players.get("bot_1");
    expect(bot.items === undefined || bot.items.length === 0).toBe(true);

    // Gian lận: gửi end_turn khi đang ở AWAIT_ROLL bị từ chối
    room.send("end_turn");
    const rej = await waitFor<any>(room, "action_result");
    expect(rej.ok).toBe(false);

    const diceP = waitFor<any>(room, "dice_result");
    room.send("roll_dice", {});
    const dice = await diceP;
    expect(dice.playerId).toBe(room.sessionId);
    expect(dice.d1).toBeGreaterThanOrEqual(1);
    expect(dice.d1).toBeLessThanOrEqual(6);
    await room.leave();
  });

  it("phòng riêng theo mã mời: cùng mã vào cùng phòng, khác mã thì không", async () => {
    const c = new Client(`ws://localhost:${PORT}`);
    const r1 = await c.joinOrCreate("game", { name: "A", code: "ABC" });
    const r2 = await c.joinOrCreate("game", { name: "B", code: "ABC" });
    const r3 = await c.joinOrCreate("game", { name: "C", code: "XYZ" });
    quiet(r1); quiet(r2); quiet(r3);
    expect(r2.roomId).toBe(r1.roomId);
    expect(r3.roomId).not.toBe(r1.roomId);
    const sp = waitFor<any>(r2, "snapshot", (x) => x.players.length === 2);
    r2.send("sync");
    const s = await sp;
    expect(s.players.map((p: any) => p.character)).toEqual(["ANH_NAM", "ANH_NAM"]); // nhân vật được trùng
    expect(new Set(s.players.map((p: any) => p.color)).size).toBe(2); // màu thì không
    await Promise.all([r1.leave(), r2.leave(), r3.leave()]);
  });

  it("người chơi hết giờ: server tự đánh; ván bot chạy tới GAME_OVER", async () => {
    const client = new Client(`ws://localhost:${PORT}`);
    const room = await client.joinOrCreate("game", { name: "AFK", code: "AFK" });
    quiet(room);
    await waitFor(room, "snapshot");
    room.send("add_bot");
    room.send("add_bot");
    room.send("add_bot");
    await waitFor<any>(room, "snapshot", (s) => s.players.length === 4);
    room.send("start_game");
    const over = await waitFor<any>(room, "game_over", () => true, 60_000);
    expect(over.ranking.length).toBe(4);
    await room.leave();
  }, 70_000);

  it("Bot chờ quân của lượt trước đi xong rồi mới tung tiếp", async () => {
    ROOM_CONFIG.animScale = 1;
    try {
      const client = new Client(`ws://localhost:${PORT}`);
      const room = await client.joinOrCreate("game", { name: "AFK2", code: "PACE" });
      quiet(room);
      await waitFor(room, "snapshot");
      room.send("add_bot");
      room.send("add_bot");
      await waitFor<any>(room, "snapshot", (s) => s.players.length === 3);
      const log: { at: number; type: string; payload: any }[] = [];
      for (const type of ["dice_result", "move", "card_drawn"]) room.onMessage(type, (payload: any) => log.push({ at: performance.now(), type, payload }));
      room.send("start_game");
      const dice = () => log.filter((x) => x.type === "dice_result");
      await waitFor<any>(room, "snapshot", () => dice().length >= 4, 60_000);
      const d = dice();
      for (let i = 1; i < d.length; i++) {
        const between = log.filter((x) => x.at >= d[i - 1].at && x.at < d[i].at) as any[];
        expect(d[i].at - d[i - 1].at).toBeGreaterThan(animationMs(between) - 60);
      }
      await room.leave();
    } finally {
      ROOM_CONFIG.animScale = 0;
    }
  }, 70_000);
});
