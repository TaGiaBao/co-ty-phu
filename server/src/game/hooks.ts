// Event-Driven Hook Pipeline: tách logic thẻ/vật phẩm/thời tiết khỏi lõi FSM.
// Mỗi hook nhận một ctx có thể sửa đổi; engine gọi pipeline tại các điểm cố định.
import { RULES } from "../data/board.ts";
import { ITEMS } from "../data/items.ts";
import { TRAFFIC_TRANSPORT_MULTIPLIER } from "../data/weather.ts";
import type { GameEngine } from "./engine.ts";
import type { PlayerModel } from "./types.ts";

export interface HookContexts {
  onTurnStart: { player: PlayerModel; skip: boolean };
  onBeforeRoll: { player: PlayerModel; steps: number; floodSlowed: boolean };
  /** Gọi cho từng ô trung gian/ô đích; đặt stop=true để cắt ngang đường đi */
  onStepMove: { player: PlayerModel; tileIndex: number; isFinal: boolean; stop: boolean };
  onCalculateFee: { player: PlayerModel; tileIndex: number; fee: number };
  /** Đặt amount=0 để miễn; jail=false để không bị bắt */
  onBeforePayFine: { player: PlayerModel; amount: number; jail: boolean };
  onBeforeJail: { player: PlayerModel; byPolice: boolean; cancelled: boolean };
}

export type HookName = keyof HookContexts;
type HookFn<K extends HookName> = (ctx: HookContexts[K], engine: GameEngine) => void;

export class HookBus {
  private hooks: { [K in HookName]?: HookFn<K>[] } = {};

  on<K extends HookName>(name: K, fn: HookFn<K>) {
    ((this.hooks[name] ??= []) as HookFn<K>[]).push(fn);
  }

  run<K extends HookName>(name: K, ctx: HookContexts[K], engine: GameEngine): HookContexts[K] {
    for (const fn of (this.hooks[name] ?? []) as HookFn<K>[]) fn(ctx, engine);
    return ctx;
  }
}

/** Đăng ký các hook mặc định (thời tiết, vật phẩm thụ động, lô cốt, chợ vỉa hè) */
export function registerDefaultHooks(bus: HookBus) {
  // ---- Thời tiết: mưa ngập lụt chia đôi số bước (làm tròn lên)
  bus.on("onBeforeRoll", (ctx, e) => {
    if (e.weather.type === "MUA_NGAP_LUT") {
      ctx.steps = Math.ceil(ctx.steps / 2);
      ctx.floodSlowed = true;
    }
  });

  // ---- Thời tiết: kẹt xe tăng phụ phí Bến Xe / Ga / Sân Bay
  bus.on("onCalculateFee", (ctx, e) => {
    if (e.weather.type === "KET_XE" && e.tileDef(ctx.tileIndex).kind === "TRANSPORT") {
      ctx.fee *= TRAFFIC_TRANSPORT_MULTIPLIER;
    }
  });

  // ---- Thẻ Thiên thần: miễn một lần trả tiền thuê (chạy sau các hệ số khác)
  bus.on("onCalculateFee", (ctx, e) => {
    if (ctx.fee > 0 && e.consumeItem(ctx.player, "THIEN_THAN")) {
      e.log(ctx.player, `${ITEMS.THIEN_THAN.name} hộ mệnh — miễn ${e.fmt(ctx.fee)} tiền thuê!`, "ITEM");
      e.toast(`${ctx.player.name} dùng Thẻ Thiên thần, khỏi trả tiền!`, "good");
      ctx.fee = 0;
    }
  });

  // ---- Vật phẩm Lô cốt: rào chắn ép dừng
  bus.on("onStepMove", (ctx, e) => {
    const tile = e.tiles[ctx.tileIndex];
    if (tile.hasBarrier) {
      tile.hasBarrier = false;
      ctx.stop = true;
      e.log(ctx.player, `Đâm vào Lô cốt tại ${e.tileDef(ctx.tileIndex).name}, phải dừng lại!`, "ITEM");
    }
  });

  // ---- Thẻ Họp chợ vỉa hè: ai bước qua/đáp vào ô có chợ phải nộp phí cho chủ đất
  bus.on("onStepMove", (ctx, e) => {
    const tile = e.tiles[ctx.tileIndex];
    if (tile.marketRounds > 0 && tile.owner && tile.owner !== ctx.player.id) {
      const owner = e.player(tile.owner);
      if (owner && !owner.isBankrupt) {
        e.pay(ctx.player, RULES.marketFee, owner.id, "Phí chợ vỉa hè");
        e.log(ctx.player, `Nộp phí chợ ${e.fmt(RULES.marketFee)} cho ${owner.name}`, "MONEY");
      }
    }
  });

  // ---- Vật phẩm thụ động: Mũ bảo hiểm miễn phạt, Trà đá giảm 50%
  bus.on("onBeforePayFine", (ctx, e) => {
    const p = ctx.player;
    if (e.consumeItem(p, "MU_BAO_HIEM")) {
      ctx.amount = 0;
      ctx.jail = false;
      e.log(p, `Đội ${ITEMS.MU_BAO_HIEM.name} — được miễn phạt!`, "ITEM");
      return;
    }
    if (ctx.amount > 0 && e.consumeItem(p, "TRA_DA")) {
      ctx.amount = Math.ceil(ctx.amount / 2);
      ctx.jail = false;
      e.log(p, `Mời CSGT ${ITEMS.TRA_DA.name} — giảm 50% tiền phạt`, "ITEM");
    }
  });

  // ---- Mũ bảo hiểm cũng cứu khỏi bị CSGT bắt (ô "Gặp CSGT – Vào Tù")
  bus.on("onBeforeJail", (ctx, e) => {
    if (ctx.byPolice && e.consumeItem(ctx.player, "MU_BAO_HIEM")) {
      ctx.cancelled = true;
      e.log(ctx.player, `Có ${ITEMS.MU_BAO_HIEM.name} đầy đủ, CSGT cho đi!`, "ITEM");
    }
  });
}
