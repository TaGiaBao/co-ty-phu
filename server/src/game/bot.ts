// AI Bot chạy trong RAM Room: dùng cho người chơi Bot, người rớt mạng (autopilot) và khi hết giờ lượt.
import { BOARD } from "../data/board.ts";
import type { GameEngine } from "./engine.ts";

const K = 1000;

/** Mức thuê nguy hiểm nhất trong 2..12 ô phía trước (đất của đối thủ còn đang chơi) → khoản cần giữ lại */
function reserve(e: GameEngine, id: string): number {
  const p = e.player(id)!;
  let worst = 0;
  for (let s = 2; s <= 12; s++) {
    const i = (p.tileIndex + s) % BOARD.length;
    const t = e.tiles[i];
    if (!t.owner || t.owner === id || t.mortgaged || e.player(t.owner)?.isBankrupt) continue;
    worst = Math.max(worst, e.baseRent(i, 7));
  }
  // xác suất trúng một ô cụ thể ~1/6 → giữ ~55% mức thuê xấu nhất, tối thiểu 700k
  return Math.min(8000 * K, Math.max(700 * K, worst * 0.55));
}

/** Ô này giúp mình gom đủ cụm màu? */
function completesGroup(e: GameEngine, id: string, tile: number): boolean {
  if (BOARD[tile].kind === "BEACH" || BOARD[tile].kind === "TRANSPORT") {
    const k = BOARD[tile].kind;
    return BOARD.filter((b) => b.kind === k && b.index !== tile).every((b) => e.tiles[b.index].owner === id);
  }
  const g = BOARD[tile].group;
  if (!g) return false;
  return BOARD.filter((b) => b.group === g && b.index !== tile).every((b) => e.tiles[b.index].owner === id);
}

/** Đối thủ nào đang sắp gom đủ cụm nhờ ô này (chỉ thiếu đúng ô này)? */
function blocksOpponent(e: GameEngine, id: string, tile: number): boolean {
  if (BOARD[tile].kind === "BEACH" || BOARD[tile].kind === "TRANSPORT") {
    const k = BOARD[tile].kind;
    const others = BOARD.filter((b) => b.kind === k && b.index !== tile).map((b) => e.tiles[b.index].owner);
    return others.every((o) => o && o !== id && o === others[0]);
  }
  const g = BOARD[tile].group;
  if (!g) return false;
  const others = BOARD.filter((b) => b.group === g && b.index !== tile).map((b) => e.tiles[b.index].owner);
  return others.length > 0 && others.every((o) => o && o !== id && o === others[0]);
}

/** Thực hiện MỘT bước hành động cho người chơi hiện tại. Trả về false nếu không làm gì. */
export function botStep(e: GameEngine, mode: "bot" | "timeout" = "bot"): boolean {
  const p = e.current;
  if (!p || p.isBankrupt) return false;
  const id = p.id;

  switch (e.phase) {
    case "AWAIT_ROLL": {
      if (p.inJail) {
        if (p.items.includes("CHIA_KHOA")) return e.useItem(id, "CHIA_KHOA").ok;
        if (mode === "bot" && p.money > 4000 * K && e.payBail(id).ok) return true;
      }
      if (mode === "bot" && e.weather.type !== "NONE" && e.weather.type !== "MUA_THUAN" && p.items.includes("QUAT_NAN")) {
        if (e.useItem(id, "QUAT_NAN").ok) return true;
      }
      if (p.travelPending && !p.inJail) {
        // Bay: ưu tiên ô trống giúp gom cụm → ô trống đắt nhất mua được → Sân Vận Động (nếu có lễ hội đáng nâng) → Xuất Phát
        const free = e.tiles
          .map((t, i) => ({ t, i }))
          .filter(({ t, i }) => !t.owner && i !== p.tileIndex && (BOARD[i].price ?? Infinity) <= p.money - 800 * K);
        const score = (i: number) => (completesGroup(e, id, i) ? 1e9 : 0) + (BOARD[i].price ?? 0);
        free.sort((a, b) => score(b.i) - score(a.i));
        const hasFest = e.tiles.some((t) => t.owner === id && t.festival >= 3);
        const target = free[0]?.i ?? (hasFest ? 20 : 0);
        if (e.travel(id, target).ok) return true;
      }
      return e.roll(id).ok;
    }
    case "ACTION": {
      if (mode === "bot") {
        const o = e.offer;
        const keep = reserve(e, id);
        if (o?.kind === "BUY") {
          // đất là tài sản (thế chấp được) → chỉ cần giữ nửa khoản dự phòng; ô gom/chặn cụm thì mua bằng mọi giá còn lại
          const key = completesGroup(e, id, o.tile) || blocksOpponent(e, id, o.tile);
          if (p.money - e.offerCost(o) >= (key ? 0 : keep * 0.5)) return e.buy(id).ok;
          return e.skipBuy(id).ok;
        }
        if (o?.kind === "TAKEOVER") {
          // Mua lại khi giúp gom cụm, chặn đối thủ sắp độc quyền, hoặc ô đã xây nhiều (thuê cao)
          const lv = e.tiles[o.tile].level;
          const worth = completesGroup(e, id, o.tile) || blocksOpponent(e, id, o.tile) || lv >= 2;
          const opponentNearMonopoly = (() => {
            const owner = e.tiles[o.tile].owner!;
            return e.monopolyOf(owner) === null && BOARD.filter((b) => b.group && e.ownsGroup(owner, b.group)).length >= 4;
          })();
          if ((worth || opponentNearMonopoly) && p.money - e.offerCost(o) >= keep && e.takeover(id).ok) return true;
          return e.skipBuy(id).ok;
        }
        if (o?.kind === "UPGRADE") {
          // ô đủ cụm màu lời gấp đôi → xây mạnh tay hơn
          const ratio = completesGroup(e, id, o.tile) ? 0.6 : 1.0;
          if (p.money - e.offerCost(o) >= keep * ratio && e.upgrade(id, o.tile).ok) return true;
          return e.skipBuy(id).ok;
        }
        if (o?.kind === "FESTIVAL_PICK") {
          // ưu tiên thành phố đang có lễ hội (hệ số tăng tiếp), không thì thành phố thuê cao nhất
          const own = e.tiles
            .map((t, i) => ({ t, i }))
            .filter(({ t, i }) => t.owner === id && BOARD[i].kind === "PROPERTY" && !t.mortgaged)
            .sort((a, b) => b.t.festival - a.t.festival || BOARD[b.i].rent![b.t.level] - BOARD[a.i].rent![a.t.level]);
          if (own[0] && e.festival(id, own[0].i).ok) return true;
          return e.skipBuy(id).ok;
        }
        if (o?.kind === "FREE_UPGRADE") {
          const best = e.tiles
            .map((t, i) => ({ t, i }))
            .filter(({ t, i }) => t.owner === id && BOARD[i].kind === "PROPERTY" && !t.mortgaged && t.level < 3)
            .sort((a, b) => (BOARD[b.i].price ?? 0) - (BOARD[a.i].price ?? 0))[0];
          if (best && e.upgrade(id, best.i).ok) return true;
          return e.skipBuy(id).ok;
        }
        // Đặt lô cốt trước mặt đối thủ kế tiếp
        if (p.items.includes("LO_COT")) {
          const next = e.activePlayers().find((o) => o.id !== id);
          if (next) {
            for (let s = 3; s <= 9; s++) {
              const tile = (next.tileIndex + s) % BOARD.length;
              if (e.useItem(id, "LO_COT", tile).ok) return true;
            }
          }
        }
      }
      return e.endTurn(id).ok;
    }
    case "LIQUIDATE": {
      // Bán nhà trước (rẻ nhất), rồi thế chấp ô rẻ nhất; hết tài sản thì phá sản
      const owned = e.tiles.map((t, i) => ({ t, i })).filter(({ t }) => t.owner === id);
      const withHouse = owned.filter(({ t }) => t.level > 0).sort((a, b) => (BOARD[a.i].buildCost ?? 0) - (BOARD[b.i].buildCost ?? 0));
      if (withHouse.length) return e.sellHouse(id, withHouse[0].i).ok;
      const mortgageable = owned.filter(({ t }) => !t.mortgaged).sort((a, b) => (BOARD[a.i].price ?? 0) - (BOARD[b.i].price ?? 0));
      if (mortgageable.length) return e.mortgage(id, mortgageable[0].i).ok;
      return e.declareBankrupt(id).ok;
    }
    default:
      return false;
  }
}

export const BOT_NAMES = ["Bác Ba Phi", "Cô Tư Bến Tre", "Chú Bảy Xe Ôm", "Anh Hai Lúa"];
