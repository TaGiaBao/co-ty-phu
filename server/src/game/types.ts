import type { ItemId } from "../data/items.ts";
import type { WeatherType } from "../data/weather.ts";
import type { DeckType } from "../data/cards.ts";

export type Phase =
  | "WAITING"       // Chờ người
  | "TURN_START"    // Đầu lượt (chuyển tiếp tức thì)
  | "AWAIT_ROLL"    // Chờ xúc xắc
  | "RESOLVING"     // Xử lý ô (chuyển tiếp tức thì)
  | "ACTION"        // Mua / Xây / Kết thúc lượt
  | "LIQUIDATE"     // Thanh lý nợ
  | "GAME_OVER";

export type Mood = "IDLE" | "HOORAY" | "SAD" | "JAIL";

export const CHARACTERS = ["ANH_NAM", "THO_NU", "GRAB", "VAN_PHONG"] as const;
export type CharacterId = (typeof CHARACTERS)[number];

/** Màu người chơi: mỗi người một màu, không trùng (nhân vật thì được trùng) */
export const PLAYER_COLORS = ["#f59e0b", "#3b82f6", "#22c55e", "#e11d74", "#8b5cf6", "#ef4444"] as const;

export interface PlayerModel {
  id: string;
  name: string;
  character: CharacterId;
  /** Mã màu trong PLAYER_COLORS */
  color: string;
  money: number;
  tileIndex: number;
  inJail: boolean;
  /** Số lần đã thử tung đôi để ra tù */
  jailTurns: number;
  skipTurns: number;
  isBankrupt: boolean;
  isBot: boolean;
  isAutoPilot: boolean;
  connected: boolean;
  items: ItemId[];
  doublesCount: number;
  mood: Mood;
  /** Đã đáp Sân Bay Quốc Tế: lượt sau được bay tới ô bất kỳ */
  travelPending: boolean;
  /** Vòng bàn đang đi (1 = chưa qua Xuất Phát lần nào) */
  lap: number;
}

export interface TileState {
  owner: string | null;
  level: number;
  mortgaged: boolean;
  hasBarrier: boolean;
  marketRounds: number;
  /** Hệ số Lễ Hội đang áp dụng (0 = không có lễ hội) */
  festival: number;
}

/** Lựa chọn đang mở cho người chơi hiện tại sau khi đáp ô */
export interface Offer {
  kind: "BUY" | "UPGRADE" | "TAKEOVER" | "FREE_UPGRADE" | "FESTIVAL_PICK";
  /** Ô liên quan (-1 với FREE_UPGRADE: chọn ô bất kỳ của mình) */
  tile: number;
  /** Cấp lúc mở lượt xây — chỉ được xây Landmark nếu đã có đủ 3 nhà từ trước */
  startLevel: number;
  /** Cấp cao nhất được xây trong lượt này (mặc định suy từ startLevel) */
  cap?: number;
}

export type WinReason = "LAST_STANDING" | "NET_WORTH" | "MONOPOLY_GROUPS" | "MONOPOLY_SIDE" | "MONOPOLY_TRANSPORT" | "MONOPOLY_BEACH";

export interface Debt {
  amount: number;
  /** null = ngân hàng */
  creditor: string | null;
  reason: string;
}

export interface LogEntry {
  id: number;
  actorName: string;
  summary: string;
  category: "PROPERTY" | "MONEY" | "CARD" | "JAIL" | "ITEM" | "WEATHER" | "SYSTEM";
}

/** Sự kiện phát cho mọi client (diễn hoạt phía Godot) */
export type GameEvent =
  | { type: "dice_result"; payload: { playerId: string; d1: number; d2: number; pathTiles: number[]; barrierTile: number; isFloodSlowed: boolean; viaXeOm: boolean } }
  | { type: "card_drawn"; payload: { playerId: string; deckType: DeckType; cardId: string; title: string; memeText: string; desc: string; art: string; moneyDelta: number } }
  | { type: "move"; payload: { playerId: string; pathTiles: number[]; teleport: boolean } }
  | { type: "toast"; payload: { text: string; kind: "info" | "good" | "bad" } }
  | { type: "game_over"; payload: { winnerId: string | null; ranking: string[]; reason: WinReason } };

export interface ActionResult {
  ok: boolean;
  reason?: string;
}

export interface Rng {
  /** Số nguyên trong [min, max) */
  int(min: number, max: number): number;
}

export type { ItemId, WeatherType, DeckType };
