import { describe, expect, it } from "vitest";
import { GameEngine } from "../src/game/engine.ts";
import { botStep } from "../src/game/bot.ts";
import { cryptoRng } from "../src/game/rng.ts";
import { CARDS } from "../src/data/cards.ts";
import { SIDES, BOARD, RULES } from "../src/data/board.ts";
import type { Rng } from "../src/game/types.ts";

/** RNG theo hàng đợi: giá trị đã nạp được dùng trước, hết thì trả min */
function queueRng() {
  const q: number[] = [];
  const rng: Rng & { push: (...v: number[]) => void } = {
    int: (min, max) => {
      const v = q.length ? q.shift()! : min;
      if (v < min || v >= max) throw new Error(`rng ${v} ngoài [${min},${max})`);
      return v;
    },
    push: (...v) => q.push(...v),
  };
  return rng;
}

function setup(n = 2) {
  const rng = queueRng();
  const e = new GameEngine({ rng, maxRounds: 0 });
  for (let i = 0; i < n; i++) e.addPlayer(`p${i}`, `P${i}`, "ANH_NAM");
  expect(e.start().ok).toBe(true);
  for (const p of e.players) p.items = []; // bỏ vật phẩm khởi đầu cho test xác định
  for (const p of e.players) p.money = RULES.startMoney; // bỏ tiền bù lượt đi để test xác định
  e.drainEvents();
  return { e, rng, a: e.players[0], b: e.players[1] };
}

describe("FSM cơ bản", () => {
  it("cần ≥2 người để bắt đầu", () => {
    const e = new GameEngine({ rng: cryptoRng });
    e.addPlayer("a", "A", "ANH_NAM");
    expect(e.start().ok).toBe(false);
    expect(e.phase).toBe("WAITING");
  });

  it("tung xúc xắc → di chuyển → hỏi mua → mua → kết thúc lượt", () => {
    const { e, rng, a, b } = setup();
    expect(e.phase).toBe("AWAIT_ROLL");
    expect(e.roll(b.id).ok).toBe(false); // chưa tới lượt
    rng.push(1, 2); // 3 ô → Chợ Đông Ba (3)
    expect(e.roll(a.id).ok).toBe(true);
    expect(a.tileIndex).toBe(3);
    expect(e.phase).toBe("ACTION");
    expect(e.pendingBuy).toBe(3);
    expect(e.buy(a.id).ok).toBe(true);
    expect(e.tiles[3].owner).toBe(a.id);
    expect(a.money).toBe(RULES.startMoney - BOARD[3].price!);
    expect(e.endTurn(a.id).ok).toBe(true);
    expect(e.current!.id).toBe(b.id);
    expect(e.phase).toBe("AWAIT_ROLL");
  });

  it("trả tiền thuê cho chủ đất", () => {
    const { e, rng, a, b } = setup();
    e.tiles[3].owner = b.id;
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney - BOARD[3].rent![0]);
    expect(b.money).toBe(RULES.startMoney + BOARD[3].rent![0]);
  });

  it("tung đôi được tung tiếp, 3 lần đôi vào tù", () => {
    const { e, rng, a } = setup();
    rng.push(3, 3); // → 6
    e.roll(a.id);
    expect(e.canRollAgain).toBe(true);
    e.endTurn(a.id);
    expect(e.current!.id).toBe(a.id);
    expect(e.phase).toBe("AWAIT_ROLL");
    rng.push(2, 2); // → 10 (thăm tù)
    e.roll(a.id);
    e.endTurn(a.id);
    rng.push(1, 1);
    e.roll(a.id);
    expect(a.inJail).toBe(true);
    expect(a.tileIndex).toBe(10);
    e.endTurn(a.id);
    expect(e.current!.id).not.toBe(a.id);
  });

  it("qua Xuất Phát nhận lương", () => {
    const { e, rng, a } = setup();
    a.tileIndex = 38;
    rng.push(1, 2); // 38 → 1
    e.roll(a.id);
    expect(a.tileIndex).toBe(1);
    expect(a.money).toBe(RULES.startMoney + RULES.goSalary);
  });

  it("ô 30 giờ là Sân Bay (không còn ô Vào tù)", () => {
    const { e, rng, a } = setup();
    a.tileIndex = 27;
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.tileIndex).toBe(30);
    expect(a.inJail).toBe(false);
    expect(a.travelPending).toBe(true);
  });

  it("ra tù: tung đôi, chìa khóa, hoặc hết 3 lượt nộp phạt", () => {
    const { e, rng, a } = setup();
    e.sendToJail(a, false);
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.inJail).toBe(true);
    expect(a.jailTurns).toBe(1);
    expect(e.phase).toBe("ACTION");

    a.items = ["CHIA_KHOA"];
    e.phase = "AWAIT_ROLL";
    expect(e.useItem(a.id, "CHIA_KHOA").ok).toBe(true);
    expect(a.inJail).toBe(false);

    e.sendToJail(a, false);
    a.jailTurns = 2;
    rng.push(1, 2);
    e.phase = "AWAIT_ROLL";
    e.roll(a.id);
    expect(a.inJail).toBe(false);
    expect(a.tileIndex).toBe(13);
    expect(a.money).toBe(RULES.startMoney - RULES.bail);
  });
});

describe("Xây nhà & thanh lý", () => {
  it("mua đất xong xây nhà ngay trên ô đó (lần đầu tối đa lv2), không xây ô khác", () => {
    const { e, rng, a } = setup();
    rng.push(1, 2); // → 3
    e.roll(a.id);
    expect(e.buy(a.id).ok).toBe(true);
    expect(e.offer?.kind).toBe("UPGRADE");
    e.tiles[1].owner = a.id;
    expect(e.upgrade(a.id, 1).ok).toBe(false); // không phải ô vừa đáp
    for (let i = 1; i <= 2; i++) expect(e.upgrade(a.id, 3).ok).toBe(true);
    expect(e.tiles[3].level).toBe(2);
    expect(e.offer).toBeNull();
    expect(e.upgrade(a.id, 3).ok).toBe(false); // lv3 phải đợi vòng sau
    expect(a.money).toBe(RULES.startMoney - BOARD[3].price! - 2 * BOARD[3].buildCost!);
  });

  it("đáp lại ô có 3 nhà → xây Landmark; cụm màu nhân đôi thuê", () => {
    const { e, rng, a } = setup();
    e.tiles[3].owner = a.id;
    e.tiles[3].level = 3;
    rng.push(1, 2);
    e.roll(a.id);
    expect(e.offer).toMatchObject({ kind: "UPGRADE", tile: 3, startLevel: 3 });
    expect(e.upgrade(a.id, 3).ok).toBe(true);
    expect(e.tiles[3].level).toBe(4);
    expect(a.money).toBe(RULES.startMoney - BOARD[3].buildCost! * RULES.landmarkCostMult);
    expect(e.baseRent(3)).toBe(BOARD[3].rent![4]);
    e.tiles[1].owner = a.id;
    e.tiles[4].owner = a.id;
    expect(e.baseRent(3)).toBe(BOARD[3].rent![4] * 2);
  });

  it("trả thuê xong được mua lại đất đối thủ giá ×2; Landmark không mua lại được", () => {
    const { e, rng, a, b } = setup();
    e.tiles[3].owner = b.id;
    e.tiles[3].level = 1;
    a.lap = 2;
    rng.push(1, 2);
    e.roll(a.id);
    const rent = BOARD[3].rent![1];
    expect(e.offer?.kind).toBe("TAKEOVER");
    const cost = (BOARD[3].price! + BOARD[3].buildCost!) * RULES.takeoverRate;
    expect(e.takeover(a.id).ok).toBe(true);
    expect(e.tiles[3].owner).toBe(a.id);
    expect(a.money).toBe(RULES.startMoney - rent - cost);
    expect(b.money).toBe(RULES.startMoney + rent + cost);
    expect(e.offer).toMatchObject({ kind: "UPGRADE", tile: 3 }); // được xây tiếp

    const s2 = setup();
    s2.e.tiles[3].owner = s2.b.id;
    s2.a.lap = 2;
    s2.e.tiles[3].level = 4;
    s2.rng.push(1, 2);
    s2.e.roll(s2.a.id);
    expect(s2.e.offer).toBeNull();
    expect(s2.e.takeover(s2.a.id).ok).toBe(false);
  });

  it("Thẻ Thiên thần miễn một lần tiền thuê", () => {
    const { e, rng, a, b } = setup();
    e.tiles[3].owner = b.id;
    a.items = ["THIEN_THAN"];
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney);
    expect(b.money).toBe(RULES.startMoney);
    expect(a.items).toEqual([]);
  });

  it("Thuế = 10% tổng tài sản", () => {
    const { e, rng, a } = setup();
    a.tileIndex = 35;
    rng.push(1, 2); // → 38
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney - RULES.startMoney * 0.1);
  });
});

describe("Luật kiểu ZingPlay", () => {
  it("người đi sau được bù tiền khởi đầu", () => {
    const e = new GameEngine({ rng: queueRng(), maxRounds: 0 });
    for (let i = 0; i < 4; i++) e.addPlayer(`p${i}`, `P${i}`, "ANH_NAM");
    e.start();
    expect(e.players.map((p) => p.money)).toEqual([0, 1, 2, 3].map((k) => RULES.startMoney + k * RULES.seatBonus));
  });

  it("độc quyền du lịch biển: sở hữu cả 4 bãi biển, mỗi dãy một bãi", () => {
    const { e, rng, a } = setup();
    for (const [x, y] of SIDES) expect(BOARD.slice(x, y + 1).filter((d) => d.kind === "BEACH").length).toBe(1);
    e.tiles[17].owner = a.id;
    e.tiles[33].owner = a.id;
    expect(e.monopolyOf(a.id)).toBeNull();
    e.tiles[24].owner = a.id;
    a.tileIndex = 4;
    rng.push(1, 2); // → 7 (Biển Vũng Tàu)
    e.roll(a.id);
    e.buy(a.id);
    expect(e.winReason).toBe("MONOPOLY_BEACH");
  });

  it("giá thành phố tăng dần theo chiều kim đồng hồ", () => {
    const prices = BOARD.filter((b) => b.kind === "PROPERTY").map((b) => b.price!);
    for (let k = 1; k < prices.length; k++) expect(prices[k]).toBeGreaterThan(prices[k - 1]);
  });

  it("không còn ô Khí Tượng; 4 ô biển thuê tăng theo số ô biển sở hữu", () => {
    expect(BOARD.some((b) => b.kind === "KHI_TUONG")).toBe(false);
    const beaches = BOARD.filter((b) => b.kind === "BEACH").map((b) => b.index);
    expect(beaches).toEqual([7, 17, 24, 33]);
    const { e, b } = setup();
    e.tiles[7].owner = b.id;
    expect(e.baseRent(7)).toBe(BOARD[7].rent![0]);
    e.tiles[17].owner = b.id;
    expect(e.baseRent(7)).toBe(BOARD[7].rent![0] * 2);
  });

  it("Sân Vận Động Trống Đồng: lễ hội tăng dần ×3 → ×4 → ×6 trên cùng thành phố", () => {
    const { e, rng, a } = setup();
    for (const i of [1, 3, 4]) e.tiles[i].owner = a.id;
    const go = () => {
      a.tileIndex = 17;
      e.phase = "AWAIT_ROLL";
      e.currentIdx = 0;
      rng.push(1, 2); // → 20
      e.roll(a.id);
    };
    go();
    expect(e.offer?.kind).toBe("FESTIVAL_PICK");
    expect(e.festival(a.id, 1).ok).toBe(true);
    expect(e.tiles[1].festival).toBe(3);
    go();
    e.festival(a.id, 1);
    expect(e.tiles[1].festival).toBe(4);
    go();
    e.festival(a.id, 1);
    expect(e.tiles[1].festival).toBe(6);
    // đổi sang thành phố khác: làm lại từ ×3, thành phố cũ hết lễ hội
    go();
    e.festival(a.id, 3);
    expect(e.tiles[3].festival).toBe(3);
    expect(e.tiles[1].festival).toBe(0);
    expect(e.baseRent(3)).toBe(BOARD[3].rent![0] * 2 * 3); // đủ cụm HỒNG ×2, lễ hội ×3
  });

  it("chọn loại nhà: mua kèm nhà một lần, hoặc xây thẳng lên cấp chọn", () => {
    const { e, rng, a } = setup();
    rng.push(1, 2); // → 3
    e.roll(a.id);
    expect(e.buy(a.id, 2).ok).toBe(true);
    expect(e.tiles[3].level).toBe(2);
    expect(a.money).toBe(RULES.startMoney - BOARD[3].price! - 2 * BOARD[3].buildCost!);
    // vòng bàn thứ 2 quay lại: xây thẳng lên cấp chọn
    a.tileIndex = 0;
    a.lap = 2;
    e.phase = "AWAIT_ROLL";
    rng.push(1, 2);
    e.roll(a.id);
    expect(e.upgradeTo(a.id, 3, 3).ok).toBe(true);
    expect(e.tiles[3].level).toBe(3);
  });

  it("Sân Bay Quốc Tế: lượt sau bay tới ô bất kỳ", () => {
    const { e, rng, a, b } = setup();
    a.tileIndex = 27;
    rng.push(1, 2); // → 30 (Sân Bay)
    e.roll(a.id);
    expect(a.travelPending).toBe(true);
    e.endTurn(a.id);
    rng.push(1, 2);
    e.roll(b.id); // b → 3
    e.endTurn(b.id);
    expect(e.travel(a.id, 39).ok).toBe(true);
    expect(a.tileIndex).toBe(39);
    expect(e.pendingBuy).toBe(39);
    expect(a.travelPending).toBe(false);
    expect(e.travel(a.id, 1).ok).toBe(false);
  });

  it("Đáp Xuất Phát: xây miễn phí 1 cấp trên đất bất kỳ của mình", () => {
    const { e, rng, a } = setup();
    e.tiles[39].owner = a.id;
    a.tileIndex = 37;
    rng.push(1, 2); // → 0
    e.roll(a.id);
    expect(e.offer?.kind).toBe("FREE_UPGRADE");
    const before = a.money;
    expect(e.upgrade(a.id, 39).ok).toBe(true);
    expect(e.tiles[39].level).toBe(1);
    expect(a.money).toBe(before);
    expect(e.upgrade(a.id, 39).ok).toBe(false); // chỉ 1 cấp
  });

  it("Thắng độc quyền 3 cụm màu", () => {
    const { e, rng, a } = setup();
    for (const i of [1, 4, 6, 8, 9, 11, 13, 14]) e.tiles[i].owner = a.id;
    rng.push(1, 2); // → 3, mua nốt cụm HỒNG
    e.roll(a.id);
    e.buy(a.id);
    expect(e.phase).toBe("GAME_OVER");
    expect(e.winnerId).toBe(a.id);
    expect(e.winReason).toBe("MONOPOLY_GROUPS");
  });

  it("Thắng độc quyền trọn một hàng / 4 bến bãi", () => {
    const { e, rng, a } = setup();
    for (const i of [1, 4, 5, 6, 7, 8, 9]) e.tiles[i].owner = a.id;
    rng.push(1, 2);
    e.roll(a.id);
    e.buy(a.id);
    expect(e.winReason).toBe("MONOPOLY_SIDE");

    const s2 = setup();
    for (const i of [15, 25]) s2.e.tiles[i].owner = s2.a.id;
    s2.a.tileIndex = 2;
    s2.rng.push(1, 2); // → 5
    s2.e.roll(s2.a.id);
    s2.e.buy(s2.a.id);
    expect(s2.e.winReason).toBe("MONOPOLY_TRANSPORT");
  });

  it("thiếu tiền → LIQUIDATE → thế chấp trả nợ → ACTION", () => {
    const { e, rng, a, b } = setup();
    e.tiles[39].owner = b.id;
    e.tiles[39].level = 3; // chung cư mini (không đủ cụm màu)
    const rent = BOARD[39].rent![3];
    e.tiles[5].owner = a.id;
    e.tiles[15].owner = a.id;
    a.money = rent - 500_000; // thiếu 500k, thế chấp Bến Xe (+1tr) là đủ
    const start = a.money;
    a.tileIndex = 36;
    rng.push(1, 2);
    e.roll(a.id);
    expect(e.phase).toBe("LIQUIDATE");
    expect(e.endTurn(a.id).ok).toBe(false);
    expect(b.money).toBe(RULES.startMoney); // chủ nợ chưa nhận tiền ảo
    expect(e.mortgage(a.id, 5).ok).toBe(true);
    expect(e.phase).toBe("ACTION");
    expect(b.money).toBe(RULES.startMoney + rent);
    expect(a.money).toBe(start + 1_000_000 - rent);
  });

  it("phá sản → tài sản về chủ nợ, còn 1 người thì GAME_OVER", () => {
    const { e, rng, a, b } = setup();
    e.tiles[39].owner = b.id;
    e.tiles[39].level = 3;
    e.tiles[37].owner = b.id;
    e.tiles[1].owner = a.id;
    e.tiles[1].mortgaged = true;
    a.money = 100_000;
    a.tileIndex = 36;
    rng.push(1, 2);
    e.roll(a.id);
    expect(e.phase).toBe("LIQUIDATE");
    expect(e.hasLiquidatableAssets(a.id)).toBe(false);
    expect(e.declareBankrupt(a.id).ok).toBe(true);
    expect(a.isBankrupt).toBe(true);
    expect(e.tiles[1].owner).toBe(b.id);
    expect(e.phase).toBe("GAME_OVER");
    expect(e.winnerId).toBe(b.id);
    expect(e.ranking).toEqual([b.id, a.id]);
  });
});

describe("Hook: vật phẩm & thời tiết", () => {
  it("Lô cốt ép dừng giữa đường và bị gỡ", () => {
    const { e, rng, a, b } = setup();
    // b đặt lô cốt ở ô 4 trước khi a đi
    e.currentIdx = 1;
    e.phase = "ACTION";
    b.items = ["LO_COT"];
    expect(e.useItem(b.id, "LO_COT", 4).ok).toBe(true);
    e.currentIdx = 0;
    e.phase = "AWAIT_ROLL";
    rng.push(3, 4); // 7 ô nhưng bị chặn ở ô 4
    e.roll(a.id);
    expect(a.tileIndex).toBe(4);
    expect(e.tiles[4].hasBarrier).toBe(false);
    const dice = e.drainEvents().find((x) => x.type === "dice_result")!;
    expect(dice.payload).toMatchObject({ barrierTile: 4, pathTiles: [1, 2, 3, 4] });
  });

  it("Vé xe ôm: chọn ô đích, không nhận lương qua Xuất Phát", () => {
    const { e, a } = setup();
    a.items = ["VE_XE_OM"];
    a.tileIndex = 35;
    expect(e.roll(a.id, { useItem: "VE_XE_OM", targetTile: 20 }).ok).toBe(false); // quá 12 ô
    expect(e.roll(a.id, { useItem: "VE_XE_OM", targetTile: 1 }).ok).toBe(true);
    expect(a.tileIndex).toBe(1);
    expect(a.money).toBe(RULES.startMoney);
    expect(a.items).toEqual([]);
  });

  it("Mưa ngập lụt chia đôi số bước (làm tròn lên)", () => {
    const { e, rng, a } = setup();
    e.weather = { type: "MUA_NGAP_LUT", rounds: 3 };
    rng.push(2, 3); // 5 → 3
    e.roll(a.id);
    expect(a.tileIndex).toBe(3);
  });

  it("Kẹt xe nhân đôi phí Bến Xe/Sân Bay; Quạt nan xua tan", () => {
    const { e, rng, a, b } = setup();
    e.tiles[5].owner = b.id;
    e.weather = { type: "KET_XE", rounds: 3 };
    rng.push(2, 3);
    e.roll(a.id);
    expect(b.money).toBe(RULES.startMoney + 500_000);
    a.items = ["QUAT_NAN"];
    expect(e.useItem(a.id, "QUAT_NAN").ok).toBe(true);
    expect(e.weather.type).toBe("NONE");
  });

  it("Thời tiết hết hạn sau số vòng", () => {
    const { e, a, b } = setup();
    e.weather = { type: "KET_XE", rounds: 1 };
    e.phase = "ACTION";
    e.endTurn(a.id);
    e.phase = "ACTION";
    e.endTurn(b.id);
    expect(e.weather.type).toBe("NONE");
    expect(e.round).toBe(2);
  });

  it("Thẻ Gặp CSGT: không mũ → vào tù; có Trà đá → giảm nửa phạt", () => {
    const { e, rng, a } = setup();
    e.deck = ["GAP_CSGT"];
    a.tileIndex = 5;
    rng.push(3, 4); // 5 → 12 (Cơ Hội)
    e.roll(a.id);
    expect(a.inJail).toBe(true);
    const ev = e.drainEvents();
    expect(ev[0].type).toBe("dice_result");
    expect(ev.find((x) => x.type === "card_drawn")!.payload).toMatchObject({ cardId: "GAP_CSGT" });

    const s = setup();
    s.e.deck = ["GAP_CSGT"];
    s.a.items = ["TRA_DA"];
    s.a.tileIndex = 5;
    s.rng.push(3, 4);
    s.e.roll(s.a.id);
    expect(s.a.inJail).toBe(false);
    expect(s.a.money).toBe(RULES.startMoney - 500_000);
  });

  it("Thẻ Giải tỏa đền bù: nhận gấp đôi giá đất, nhà về cấp 0", () => {
    const { e, rng, a } = setup();
    e.deck = ["GIAI_TOA"];
    e.tiles[39].owner = a.id;
    e.tiles[39].level = 2;
    a.tileIndex = 5;
    rng.push(3, 4);
    e.roll(a.id);
    expect(e.tiles[39].level).toBe(0);
    expect(a.money).toBe(RULES.startMoney + 8_000_000);
  });

  it("Thẻ Họp chợ: người đi qua nộp phí cho chủ đất", () => {
    const { e, rng, a, b } = setup();
    e.tiles[3].owner = b.id;
    e.tiles[3].marketRounds = 2;
    rng.push(2, 3); // 0 → 5, đi qua ô 3
    e.roll(a.id);
    expect(b.money).toBe(RULES.startMoney + RULES.marketFee);
  });

  it("Thẻ Bún chả cho đi tiếp", () => {
    const { e, rng, a } = setup();
    e.deck = ["BUN_CHA"];
    a.tileIndex = 5;
    rng.push(3, 4);
    e.roll(a.id);
    e.endTurn(a.id);
    expect(e.current!.id).toBe(a.id);
    expect(e.phase).toBe("AWAIT_ROLL");
  });

  it("Mất lượt do kẹt xe", () => {
    const { e, a, b } = setup(3);
    b.skipTurns = 1;
    e.phase = "ACTION";
    e.endTurn(a.id);
    expect(e.current!.id).toBe("p2");
    expect(b.skipTurns).toBe(0);
  });
});

describe("Bot", () => {
  it("4 bot tự chơi tới khi kết thúc ván (CSPRNG thật)", () => {
    for (let game = 0; game < 20; game++) {
      const e = new GameEngine({ rng: cryptoRng, maxRounds: 60 });
      for (let i = 0; i < 4; i++) e.addPlayer(`b${i}`, `Bot${i}`, "GRAB", true);
      e.start();
      let steps = 0;
      while (e.phase !== "GAME_OVER" && steps < 20000) {
        expect(botStep(e)).toBe(true);
        steps++;
        // Bất biến: chỉ người đang có lượt mới có thể âm tiền (đang nợ)
        for (const p of e.players) expect(p.money).toBeGreaterThanOrEqual(0);
      }
      expect(e.phase).toBe("GAME_OVER");
      expect(e.ranking.length).toBe(4);
    }
  });
});

describe("Màu người chơi", () => {
  it("màu không trùng, nhân vật được trùng", () => {
    const e = new GameEngine({ rng: cryptoRng });
    e.addPlayer("a", "A", "GRAB", false, "#3b82f6");
    e.addPlayer("b", "B", "GRAB", false, "#3b82f6");
    expect(e.players[0].color).toBe("#3b82f6");
    expect(e.players[1].color).not.toBe("#3b82f6");
    expect(e.players[1].character).toBe("GRAB");
    expect(e.setColor("b", "#3b82f6").ok).toBe(false);
    expect(e.setColor("b", "#8b5cf6").ok).toBe(true);
    expect(e.setColor("b", "#000000").ok).toBe(false);
  });
});

describe("Bàn cờ & thẻ Khí Tượng", () => {
  /** p0 đi từ ô 5 tới ô Cơ Hội 12 và rút thẻ chỉ định */
  const draw = (cardId: string, prep?: (s: ReturnType<typeof setup>) => void) => {
    const s = setup();
    s.e.deck = [cardId];
    s.a.tileIndex = 5;
    prep?.(s);
    s.rng.push(3, 4);
    s.e.roll(s.a.id);
    return s;
  };

  it("một ô Thuế ở 38, mỗi góc một ô Cơ Hội", () => {
    expect(BOARD.filter((b) => b.kind === "TAX").map((b) => b.index)).toEqual([38]);
    expect(BOARD.filter((b) => b.kind === "CO_HOI").map((b) => b.index)).toEqual([2, 12, 22, 32]);
    // ngoài bến xe/ga và bãi biển, ô mua được nào cũng xây nhà được; mỗi nhóm màu đúng 3 ô
    expect(BOARD.filter((b) => b.price && !["TRANSPORT", "BEACH"].includes(b.kind)).every((b) => b.kind === "PROPERTY" && b.rent!.length === 5)).toBe(true);
    for (const g of new Set(BOARD.flatMap((b) => b.group ?? []))) expect(BOARD.filter((b) => b.group === g).length).toBe(3);
    expect(BOARD.map((b) => b.index)).toEqual(BOARD.map((_, i) => i));
  });

  it("chồng thẻ ô Cơ Hội có cả thẻ Khí Tượng; tác dụng thẻ Khí Tượng không trùng nhau", () => {
    const { e } = setup();
    expect(e.deck.length).toBe(CARDS.length);
    const fx = CARDS.filter((c) => c.deck === "KHI_TUONG").map((c) => (c.effect.type === "WEATHER" ? c.effect.weather : c.effect.type));
    expect(fx.length).toBe(11);
    expect(new Set(fx).size).toBe(fx.length);
    expect(CARDS.every((c) => c.desc.length > 0)).toBe(true);
  });

  it("thẻ Khí Tượng báo đúng loại và tác dụng cho client", () => {
    const { e } = draw("NANG_NONG");
    expect(e.drainEvents().find((x) => x.type === "card_drawn")!.payload).toMatchObject({ deckType: "KHI_TUONG", cardId: "NANG_NONG", desc: expect.any(String) });
    expect(e.weather).toEqual({ type: "NANG_NONG", rounds: 3 });
  });

  it("Nắng nóng: thuê bãi biển ×3", () => {
    const { e, rng, a, b } = setup();
    e.tiles[7].owner = b.id;
    e.weather = { type: "NANG_NONG", rounds: 3 };
    rng.push(3, 4);
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney - BOARD[7].rent![0] * 3);
    expect(e.snapshot().tiles[7].rent).toBe(BOARD[7].rent![0] * 3);
  });

  it("Sương mù: không được mua lại đất", () => {
    const { e, rng, a, b } = setup();
    e.tiles[3].owner = b.id;
    a.lap = 2;
    e.weather = { type: "SUONG_MU", rounds: 2 };
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney - BOARD[3].rent![0]);
    expect(e.offer).toBeNull();
    expect(e.takeover(a.id).ok).toBe(false);
  });

  it("Triều cường: ô 1–9 miễn thuê, không tốn Thẻ Thiên thần", () => {
    const { e, rng, a, b } = setup();
    e.tiles[3].owner = b.id;
    a.items = ["THIEN_THAN"];
    e.weather = { type: "TRIEU_CUONG", rounds: 2 };
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney);
    expect(a.items).toEqual(["THIEN_THAN"]);
    expect(e.weatherRentFactor(11)).toBe(1);
  });

  it("Mưa thuận gió hòa: lương qua Xuất Phát ×2", () => {
    const { e, rng, a } = setup();
    a.tileIndex = 38;
    e.weather = { type: "MUA_THUAN", rounds: 3 };
    rng.push(1, 2);
    e.roll(a.id);
    expect(a.money).toBe(RULES.startMoney + RULES.goSalary * 2);
  });

  it("Bão về: mỗi người giảm 1 cấp một căn nhà, Landmark an toàn", () => {
    const { e } = draw("BAO_TO", ({ e, a, b }) => {
      e.tiles[1].owner = a.id; e.tiles[1].level = 2;
      e.tiles[39].owner = b.id; e.tiles[39].level = 4;
    });
    expect(e.tiles[1].level).toBe(1);
    expect(e.tiles[39].level).toBe(4);
  });

  it("Mưa đá: ai cũng trả theo số cấp nhà, người khác không bị âm tiền", () => {
    const { a, b } = draw("MUA_DA", ({ e, a, b }) => {
      e.tiles[1].owner = a.id; e.tiles[1].level = 2;
      e.tiles[39].owner = b.id; e.tiles[39].level = 3;
      b.money = 50_000;
    });
    expect(a.money).toBe(RULES.startMoney - 200_000);
    expect(b.money).toBe(0);
  });

  it("Sấm sét: người nhiều tiền mặt nhất mất 10%", () => {
    const { a, b } = draw("SAM_SET", ({ b }) => { b.money = 20_000_000; });
    expect(b.money).toBe(18_000_000);
    expect(a.money).toBe(RULES.startMoney);
  });

  it("Trời quang: hết thời tiết xấu và nhận 1 triệu", () => {
    const { e, a } = draw("TROI_DEP", ({ e }) => { e.weather = { type: "KET_XE", rounds: 3 }; });
    expect(e.weather.type).toBe("NONE");
    expect(a.money).toBe(RULES.startMoney + 1_000_000);
  });

  it("Vé máy bay giá rẻ: tới Sân Bay Quốc Tế, lượt sau được bay", () => {
    const { a } = draw("DU_LICH");
    expect(a.tileIndex).toBe(30);
    expect(a.travelPending).toBe(true);
  });
});

describe("Bãi biển 2 cấp: cờ → ô dù", () => {
  const land = (s: ReturnType<typeof setup>) => {
    s.a.tileIndex = 0;
    s.e.phase = "AWAIT_ROLL";
    s.e.currentIdx = 0;
    s.rng.push(3, 4); // → 7 (Biển Vũng Tàu)
    s.e.roll(s.a.id);
  };
  const beach = BOARD[7];

  it("lần đầu dừng: chỉ cắm cờ dù đòi ô dù; lần 2 mới lên ô dù, thuê gấp đôi, tối đa 2 cấp", () => {
    const s = setup();
    land(s);
    expect(s.e.snapshot().offer).toMatchObject({ kind: "BUY", maxLevel: 0 });
    expect(s.e.buy(s.a.id, 1).ok).toBe(true);
    expect(s.e.tiles[7].level).toBe(0);
    expect(s.a.money).toBe(RULES.startMoney - beach.price!);
    expect(s.e.offer).toBeNull();
    land(s);
    expect(s.e.snapshot().offer).toMatchObject({ kind: "UPGRADE", tile: 7, maxLevel: 1, cost: beach.buildCost });
    expect(s.e.upgradeTo(s.a.id, 7, 2).ok).toBe(false);
    expect(s.e.upgradeTo(s.a.id, 7, 1).ok).toBe(true);
    expect(s.e.baseRent(7)).toBe(beach.rent![0] * 2);
    land(s);
    expect(s.e.offer).toBeNull();
  });

  it("mua lại bãi của người khác: chưa được cắm ô dù ngay, phải dừng lại lần nữa", () => {
    const s = setup();
    s.e.tiles[7].owner = s.b.id;
    s.a.lap = 2;
    land(s);
    expect(s.e.takeover(s.a.id).ok).toBe(true);
    expect(s.e.offer).toBeNull();
    land(s);
    expect(s.e.offer).toMatchObject({ kind: "UPGRADE", tile: 7 });
  });

  it("xây miễn phí, bão, mưa đá không tính ô dù; bán được ô dù để trả nợ", () => {
    const s = setup();
    s.e.tiles[7].owner = s.a.id;
    s.e.tiles[7].level = 1;
    s.e.phase = "ACTION";
    s.e.offer = { kind: "FREE_UPGRADE", tile: -1, startLevel: 0 };
    s.e.tiles[17].owner = s.a.id;
    expect(s.e.upgrade(s.a.id, 17).ok).toBe(false);
    for (const card of ["BAO_TO", "MUA_DA"]) {
      s.e.deck = [card];
      s.e.phase = "AWAIT_ROLL";
      s.a.tileIndex = 5;
      s.rng.push(3, 4);
      s.e.roll(s.a.id);
    }
    expect(s.e.tiles[7].level).toBe(1);
    expect(s.a.money).toBe(RULES.startMoney);
    expect(s.e.sellHouse(s.a.id, 7).ok).toBe(true);
    expect(s.a.money).toBe(RULES.startMoney + beach.buildCost! * RULES.sellHouseRate);
  });
});

describe("Cấp nhà theo vòng bàn", () => {
  const go = (s: ReturnType<typeof setup>, who: number) => {
    const p = s.e.players[who];
    p.tileIndex = 0;
    s.e.phase = "AWAIT_ROLL";
    s.e.currentIdx = who;
    s.rng.push(1, 2); // → 3
    s.e.roll(p.id);
  };

  it("mua chọn sẵn cấp: cao nhất lv2 dù đòi lv3, không hỏi lại", () => {
    const s = setup();
    go(s, 0);
    expect(s.e.snapshot().offer).toMatchObject({ kind: "BUY", maxLevel: 2 });
    s.e.buy(s.a.id, 3);
    expect(s.e.tiles[3].level).toBe(2);
    expect(s.e.offer).toBeNull();
  });

  it("vòng 1: đất mình chỉ tới lv2, đất người khác không mua lại được", () => {
    const s = setup();
    s.e.tiles[3] = { ...s.e.tiles[3], owner: s.a.id, level: 1 };
    go(s, 0);
    expect(s.e.upgradeTo(s.a.id, 3, 3).ok).toBe(false);
    expect(s.e.upgradeTo(s.a.id, 3, 2).ok).toBe(true);
    go(s, 1);
    expect(s.e.offer).toBeNull();
    expect(s.e.takeover(s.b.id).ok).toBe(false);
  });

  it("vòng 2: quay lại đất mình thì lên lv3", () => {
    const s = setup();
    s.e.tiles[3] = { ...s.e.tiles[3], owner: s.a.id, level: 2 };
    s.a.lap = 2;
    go(s, 0);
    expect(s.e.upgradeTo(s.a.id, 3, 3).ok).toBe(true);
    expect(s.e.tiles[3].level).toBe(3);
  });

  it("vòng 2: người khác mua lại rồi lên lv3, đổi chủ; chưa được xây Landmark", () => {
    const s = setup();
    s.e.tiles[3] = { ...s.e.tiles[3], owner: s.a.id, level: 2 };
    s.b.lap = 2;
    go(s, 1);
    expect(s.e.takeover(s.b.id).ok).toBe(true);
    expect(s.e.tiles[3]).toMatchObject({ owner: s.b.id, level: 2 });
    expect(s.e.upgradeTo(s.b.id, 3, 4).ok).toBe(false);
    expect(s.e.upgradeTo(s.b.id, 3, 3).ok).toBe(true);
    expect(s.e.offer).toBeNull();
  });

  it("qua Xuất Phát thì sang vòng bàn mới", () => {
    const s = setup();
    s.a.tileIndex = 38;
    s.rng.push(1, 2);
    s.e.roll(s.a.id);
    expect(s.a.lap).toBe(2);
    expect(s.b.lap).toBe(1);
    expect(s.e.snapshot().players[0].lap).toBe(2);
  });
});
