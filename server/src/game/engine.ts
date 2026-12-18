// Lõi luật chơi server-authoritative: FSM turnPhase + sổ tiền trong trận.
// Không phụ thuộc mạng — Room chỉ gọi các hàm hành động và phát events/snapshot.
import { BOARD, BOARD_SIZE, FIRST_BUILD_LEVEL, JAIL_INDEX, STADIUM_INDEX, TAKEOVER_LAP, LEVEL_NAMES, MAX_HOUSE_LEVEL, MAX_LEVEL, RULES, SIDES, TRAVEL_INDEX, groupTiles, investedValue, levelCost, levelName, maxLevelOf, type TileDef } from "../data/board.ts";
import { CARDS, type CardDef } from "../data/cards.ts";
import { ITEMS, ITEM_IDS, type ItemId } from "../data/items.ts";
import { FLOODED_TILES, HARVEST_SALARY_MULTIPLIER, HEAT_BEACH_MULTIPLIER, TRAFFIC_TRANSPORT_MULTIPLIER, WEATHER_NAMES, type WeatherType } from "../data/weather.ts";
import { HookBus, registerDefaultHooks } from "./hooks.ts";
import { shuffle } from "./rng.ts";
import { PLAYER_COLORS } from "./types.ts";
import type { ActionResult, CharacterId, Debt, GameEvent, LogEntry, Offer, Phase, PlayerModel, Rng, TileState, WinReason } from "./types.ts";

const OK: ActionResult = { ok: true };
const fail = (reason: string): ActionResult => ({ ok: false, reason });

export interface EngineOptions {
  rng: Rng;
  maxRounds?: number;
  startMoney?: number;
}

export class GameEngine {
  phase: Phase = "WAITING";
  players: PlayerModel[] = [];
  tiles: TileState[] = BOARD.map(() => ({ owner: null, level: 0, mortgaged: false, hasBarrier: false, marketRounds: 0, festival: 0 }));
  currentIdx = 0;
  round = 1;
  weather: { type: WeatherType; rounds: number } = { type: "NONE", rounds: 0 };
  /** Chồng thẻ ở ô Cơ Hội (id thẻ, gồm cả thẻ Khí Tượng) */
  deck: string[] = [];
  /** Lựa chọn mua / xây / mua lại đang mở cho người chơi hiện tại */
  offer: Offer | null = null;
  debts: Debt[] = [];
  canRollAgain = false;
  extraTurn = false;
  lastDice: [number, number] = [0, 0];
  winnerId: string | null = null;
  winReason: WinReason | null = null;
  /** Thứ hạng chung cuộc: người đầu tiên là hạng 1 */
  ranking: string[] = [];
  logs: LogEntry[] = [];
  /** Tăng sau mỗi hành động thành công — Room dùng để đặt lại đồng hồ lượt */
  version = 0;
  /** Lịch sử xúc xắc để ghi audit log */
  diceHistory: { playerId: string; d1: number; d2: number }[] = [];

  readonly hooks = new HookBus();
  private events: GameEvent[] = [];
  private logSeq = 0;
  private bankruptOrder: string[] = [];
  private rng: Rng;
  private maxRounds: number;
  private startMoney: number;

  constructor(opts: EngineOptions) {
    this.rng = opts.rng;
    this.maxRounds = opts.maxRounds ?? RULES.maxRounds;
    this.startMoney = opts.startMoney ?? RULES.startMoney;
    registerDefaultHooks(this.hooks);
  }

  // ================= Truy vấn =================
  get current(): PlayerModel | undefined {
    return this.players[this.currentIdx];
  }
  player(id: string) {
    return this.players.find((p) => p.id === id);
  }
  tileDef(i: number): TileDef {
    return BOARD[i];
  }
  activePlayers() {
    return this.players.filter((p) => !p.isBankrupt);
  }
  fmt(v: number) {
    return v >= 1_000_000 ? `${+(v / 1_000_000).toFixed(2)}tr` : `${Math.round(v / 1000)}k`;
  }
  debtTotal() {
    return this.debts.reduce((s, d) => s + d.amount, 0);
  }
  netWorth(p: PlayerModel) {
    let total = p.money - (p.id === this.current?.id ? this.debtTotal() : 0);
    this.tiles.forEach((t, i) => {
      if (t.owner !== p.id) return;
      const d = BOARD[i];
      total += t.mortgaged ? (d.price ?? 0) * RULES.mortgageRate : (d.price ?? 0) + t.level * (d.buildCost ?? 0);
    });
    return total;
  }
  /** Ô đang được đề nghị mua (tương thích client cũ) */
  get pendingBuy(): number | null {
    return this.offer?.kind === "BUY" ? this.offer.tile : null;
  }
  /** Chi phí mua lại ô `i` từ chủ hiện tại */
  takeoverCost(i: number) {
    return investedValue(BOARD[i], this.tiles[i].level) * RULES.takeoverRate;
  }
  /** Cấp cao nhất được xây tới trong lượt xây hiện tại */
  maxBuildLevel(offer: Offer) {
    if (offer.kind === "BUY") return BOARD[offer.tile].kind === "PROPERTY" ? FIRST_BUILD_LEVEL : 0; // bãi biển: mua chỉ cắm cờ
    if (offer.tile >= 0 && BOARD[offer.tile].kind === "BEACH") return maxLevelOf(BOARD[offer.tile]);
    if (offer.cap !== undefined) return offer.cap;
    return offer.startLevel >= MAX_HOUSE_LEVEL ? MAX_LEVEL : MAX_HOUSE_LEVEL;
  }
  ownsGroup(playerId: string, group: string) {
    return groupTiles(group).every((t) => this.tiles[t.index].owner === playerId);
  }
  drainEvents(): GameEvent[] {
    const e = this.events;
    this.events = [];
    return e;
  }

  // ================= Tiện ích nội bộ (dùng cả từ hooks) =================
  log(p: PlayerModel | null, summary: string, category: LogEntry["category"]) {
    this.logs.push({ id: ++this.logSeq, actorName: p?.name ?? "Hệ thống", summary, category });
    if (this.logs.length > 40) this.logs.shift();
  }
  emit(ev: GameEvent) {
    this.events.push(ev);
  }
  toast(text: string, kind: "info" | "good" | "bad" = "info") {
    this.emit({ type: "toast", payload: { text, kind } });
  }
  consumeItem(p: PlayerModel, item: ItemId) {
    const i = p.items.indexOf(item);
    if (i < 0) return false;
    p.items.splice(i, 1);
    return true;
  }
  giveItem(p: PlayerModel, item?: ItemId) {
    if (p.items.length >= RULES.maxItems) return null;
    const it = item ?? ITEM_IDS[this.rng.int(0, ITEM_IDS.length)];
    p.items.push(it);
    return it;
  }
  /**
   * Thanh toán. Nếu không đủ tiền mặt, khoản nợ được ghi lại và người chơi
   * phải thanh lý (LIQUIDATE) trước khi chủ nợ nhận tiền — tránh "tiền ảo".
   * Chỉ người chơi đang có lượt mới có thể mắc nợ; người khác trả tối đa số dư.
   */
  pay(p: PlayerModel, amount: number, creditorId: string | null, reason: string) {
    if (amount <= 0) return;
    const creditor = creditorId ? this.player(creditorId) : undefined;
    if (p.money >= amount) {
      p.money -= amount;
      if (creditor) creditor.money += amount;
      p.mood = "SAD";
      return;
    }
    if (p.id !== this.current?.id) {
      const paid = Math.max(0, p.money);
      p.money -= paid;
      if (creditor) creditor.money += paid;
      return;
    }
    this.debts.push({ amount, creditor: creditorId, reason });
    p.mood = "SAD";
  }

  // ================= Phòng chờ =================
  /** Màu chưa ai dùng: ưu tiên màu yêu cầu */
  freeColor(wanted?: string, exceptId?: string) {
    const used = new Set(this.players.filter((p) => p.id !== exceptId).map((p) => p.color));
    if (wanted && (PLAYER_COLORS as readonly string[]).includes(wanted) && !used.has(wanted)) return wanted;
    return PLAYER_COLORS.find((c) => !used.has(c)) ?? PLAYER_COLORS[0];
  }

  setColor(id: string, color: string): ActionResult {
    if (this.phase !== "WAITING") return fail("Chỉ đổi màu trong phòng chờ");
    const p = this.player(id);
    if (!p) return fail("Không ở trong phòng");
    if (!(PLAYER_COLORS as readonly string[]).includes(color)) return fail("Màu không hợp lệ");
    if (this.players.some((o) => o.id !== id && o.color === color)) return fail("Màu này đã có người chọn");
    p.color = color;
    this.version++;
    return OK;
  }

  setCharacter(id: string, character: CharacterId): ActionResult {
    if (this.phase !== "WAITING") return fail("Chỉ đổi nhân vật trong phòng chờ");
    const p = this.player(id);
    if (!p) return fail("Không ở trong phòng");
    p.character = character;
    this.version++;
    return OK;
  }

  addPlayer(id: string, name: string, character: CharacterId, isBot = false, color?: string): ActionResult {
    if (this.phase !== "WAITING") return fail("Ván đã bắt đầu");
    if (this.players.length >= 4) return fail("Phòng đã đủ 4 người");
    if (this.player(id)) return fail("Đã ở trong phòng");
    this.players.push({
      id, name, character, isBot, color: this.freeColor(color),
      money: this.startMoney, tileIndex: 0, inJail: false, jailTurns: 0, skipTurns: 0,
      isBankrupt: false, isAutoPilot: false, connected: true, items: [], doublesCount: 0, mood: "IDLE", travelPending: false, lap: 1,
    });
    this.log(null, `${name} vào phòng`, "SYSTEM");
    this.version++;
    return OK;
  }

  removePlayer(id: string) {
    if (this.phase !== "WAITING") return;
    this.players = this.players.filter((p) => p.id !== id);
    this.version++;
  }

  start(): ActionResult {
    if (this.phase !== "WAITING") return fail("Ván đã bắt đầu");
    if (this.players.length < 2) return fail("Cần tối thiểu 2 người chơi");
    // ô Cơ Hội rút từ chồng trộn chung thẻ Cơ Hội + thẻ Khí Tượng
    this.deck = shuffle(CARDS.map((c) => c.id), this.rng);
    for (const p of this.players) for (let i = 0; i < RULES.startItems; i++) this.giveItem(p);
    // bù lợi thế đi trước cho người đi sau
    this.players.forEach((p, k) => {
      if (k > 0) {
        p.money += k * RULES.seatBonus;
        this.log(p, `Đi lượt thứ ${k + 1}: được bù ${this.fmt(k * RULES.seatBonus)}`, "MONEY");
      }
    });
    this.currentIdx = 0;
    this.log(null, "Ván đấu bắt đầu!", "SYSTEM");
    this.beginTurn();
    this.version++;
    return OK;
  }

  // ================= FSM =================
  private beginTurn() {
    const p = this.current!;
    this.phase = "TURN_START";
    this.offer = null;
    this.canRollAgain = false;
    this.extraTurn = false;
    p.doublesCount = 0;
    if (!p.inJail) p.mood = "IDLE";
    const ctx = this.hooks.run("onTurnStart", { player: p, skip: p.skipTurns > 0 }, this);
    if (ctx.skip) {
      p.skipTurns = Math.max(0, p.skipTurns - 1);
      this.log(p, "Mất lượt (kẹt xe)", "SYSTEM");
      this.toast(`${p.name} bị mất lượt!`, "bad");
      this.advanceTurn();
      return;
    }
    this.phase = "AWAIT_ROLL";
  }

  private advanceTurn() {
    if (this.phase === "GAME_OVER") return;
    const n = this.players.length;
    let idx = this.currentIdx;
    for (let i = 0; i < n; i++) {
      const next = (idx + 1) % n;
      if (next <= idx) this.onNewRound();
      idx = next;
      if (!this.players[idx].isBankrupt) break;
    }
    if ((this.phase as Phase) === "GAME_OVER") return;
    this.currentIdx = idx;
    this.beginTurn();
  }

  private onNewRound() {
    this.round++;
    if (this.weather.type !== "NONE") {
      this.weather.rounds--;
      if (this.weather.rounds <= 0) {
        this.log(null, `${WEATHER_NAMES[this.weather.type]} đã qua`, "WEATHER");
        this.weather = { type: "NONE", rounds: 0 };
      }
    }
    for (const t of this.tiles) if (t.marketRounds > 0) t.marketRounds--;
    if (this.maxRounds > 0 && this.round > this.maxRounds) this.endByNetWorth();
  }

  private isTurnOf(id: string) {
    return this.current?.id === id && !this.current.isBankrupt;
  }

  /** Sau khi xử lý ô xong: nợ → LIQUIDATE, ngược lại → ACTION */
  private finishResolution() {
    if (this.phase === "GAME_OVER") return;
    this.phase = this.debts.length > 0 ? "LIQUIDATE" : "ACTION";
    if (this.phase === "LIQUIDATE") {
      this.toast(`${this.current!.name} thiếu ${this.fmt(this.debtTotal() - this.current!.money)} — cần thanh lý tài sản!`, "bad");
    }
  }

  // ================= Tung xúc xắc & di chuyển =================
  roll(id: string, opts: { useItem?: string; targetTile?: number } = {}): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase !== "AWAIT_ROLL") return fail("Không thể tung xúc xắc lúc này");
    const p = this.current!;

    if (opts.useItem === "VE_XE_OM") return this.rideXeOm(p, opts.targetTile);
    if (opts.useItem) return fail("Vật phẩm không dùng thay xúc xắc được");

    p.travelPending = false;
    this.phase = "RESOLVING";
    const d1 = this.rng.int(1, 7);
    const d2 = this.rng.int(1, 7);
    const doubles = d1 === d2;
    this.lastDice = [d1, d2];
    this.diceHistory.push({ playerId: p.id, d1, d2 });

    if (p.inJail) {
      if (doubles) {
        p.inJail = false;
        p.jailTurns = 0;
        this.log(p, `Tung đôi ${d1}-${d2}, ra tù!`, "JAIL");
      } else {
        p.jailTurns++;
        if (p.jailTurns >= RULES.maxJailTurns) {
          p.inJail = false;
          p.jailTurns = 0;
          this.pay(p, RULES.bail, null, "Nộp phạt ra tù");
          this.log(p, `Hết hạn giam, nộp ${this.fmt(RULES.bail)} để ra tù`, "JAIL");
        } else {
          this.emit({ type: "dice_result", payload: { playerId: p.id, d1, d2, pathTiles: [], barrierTile: -1, isFloodSlowed: false, viaXeOm: false } });
          this.log(p, `Tung ${d1}-${d2}, vẫn ngồi tù (${p.jailTurns}/${RULES.maxJailTurns})`, "JAIL");
          this.finishResolution();
          this.version++;
          return OK;
        }
      }
    } else if (doubles) {
      p.doublesCount++;
      if (p.doublesCount >= 3) {
        this.emit({ type: "dice_result", payload: { playerId: p.id, d1, d2, pathTiles: [], barrierTile: -1, isFloodSlowed: false, viaXeOm: false } });
        this.log(p, "Tung đôi 3 lần liên tiếp — bị CSGT tuýt còi!", "JAIL");
        this.sendToJail(p, false);
        this.finishResolution();
        this.version++;
        return OK;
      }
      this.canRollAgain = true;
    }

    const roll = this.hooks.run("onBeforeRoll", { player: p, steps: d1 + d2, floodSlowed: false }, this);
    const { path, barrierTile } = this.moveForward(p, roll.steps, true);
    this.emit({ type: "dice_result", payload: { playerId: p.id, d1, d2, pathTiles: path, barrierTile, isFloodSlowed: roll.floodSlowed, viaXeOm: false } });
    this.log(p, `Tung ${d1}-${d2}${roll.floodSlowed ? ` (ngập lụt, chỉ đi ${roll.steps} ô)` : ""} → ${BOARD[p.tileIndex].name}`, "SYSTEM");
    this.resolveTile(p, d1 + d2, 0);
    this.finishResolution();
    this.version++;
    return OK;
  }

  /** Sân Bay Quốc Tế: thay vì tung xúc xắc, bay tới ô bất kỳ (qua Xuất Phát vẫn nhận lương) */
  travel(id: string, target: number): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase !== "AWAIT_ROLL") return fail("Không thể bay lúc này");
    const p = this.current!;
    if (!p.travelPending) return fail("Bạn không có vé máy bay");
    if (p.inJail) return fail("Đang ngồi tù");
    if (!Number.isInteger(target) || target < 0 || target >= BOARD_SIZE || target === p.tileIndex) return fail("Ô đích không hợp lệ");
    p.travelPending = false;
    this.phase = "RESOLVING";
    const steps = (target - p.tileIndex + BOARD_SIZE) % BOARD_SIZE;
    const { path } = this.moveForward(p, steps, true, false);
    this.emit({ type: "move", payload: { playerId: p.id, pathTiles: path, teleport: false } });
    this.log(p, `Bay tới ${BOARD[p.tileIndex].name}`, "SYSTEM");
    this.resolveTile(p, 7, 0);
    this.finishResolution();
    this.version++;
    return OK;
  }

  private rideXeOm(p: PlayerModel, target?: number): ActionResult {
    if (p.inJail) return fail("Đang ngồi tù, không gọi xe ôm được");
    if (typeof target !== "number" || !Number.isInteger(target) || target < 0 || target >= BOARD_SIZE) return fail("Ô đích không hợp lệ");
    const steps = (target - p.tileIndex + BOARD_SIZE) % BOARD_SIZE;
    if (steps < 1 || steps > 12) return fail("Xe ôm chỉ chở tối đa 12 ô phía trước");
    if (!this.consumeItem(p, "VE_XE_OM")) return fail("Bạn không có Vé xe ôm");
    this.phase = "RESOLVING";
    // Chống trục lợi: đi xe ôm qua Xuất Phát không nhận lương
    const { path, barrierTile } = this.moveForward(p, steps, false);
    this.emit({ type: "dice_result", payload: { playerId: p.id, d1: 0, d2: 0, pathTiles: path, barrierTile, isFloodSlowed: false, viaXeOm: true } });
    this.log(p, `Gọi xe ôm tới ${BOARD[p.tileIndex].name}`, "ITEM");
    this.resolveTile(p, 7, 0);
    this.finishResolution();
    this.version++;
    return OK;
  }

  /** Đi từng bước, chạy hook onStepMove trên từng ô (lô cốt, chợ vỉa hè) */
  private moveForward(p: PlayerModel, steps: number, collectGo: boolean, stepHooks = true) {
    const path: number[] = [];
    let barrierTile = -1;
    for (let i = 1; i <= steps; i++) {
      p.tileIndex = (p.tileIndex + 1) % BOARD_SIZE;
      path.push(p.tileIndex);
      if (p.tileIndex === 0) p.lap++;
      if (p.tileIndex === 0 && collectGo) {
        const salary = RULES.goSalary * (this.weather.type === "MUA_THUAN" ? HARVEST_SALARY_MULTIPLIER : 1);
        p.money += salary;
        this.log(p, `Qua Xuất Phát nhận lương ${this.fmt(salary)}`, "MONEY");
      }
      if (!stepHooks) continue;
      const ctx = this.hooks.run("onStepMove", { player: p, tileIndex: p.tileIndex, isFinal: i === steps, stop: false }, this);
      if (ctx.stop) {
        barrierTile = p.tileIndex;
        break;
      }
    }
    return { path, barrierTile };
  }

  private moveBackward(p: PlayerModel, steps: number) {
    const path: number[] = [];
    for (let i = 0; i < steps; i++) {
      p.tileIndex = (p.tileIndex - 1 + BOARD_SIZE) % BOARD_SIZE;
      path.push(p.tileIndex);
    }
    return path;
  }

  sendToJail(p: PlayerModel, byPolice: boolean) {
    const ctx = this.hooks.run("onBeforeJail", { player: p, byPolice, cancelled: false }, this);
    if (ctx.cancelled) return false;
    p.tileIndex = JAIL_INDEX;
    p.inJail = true;
    p.jailTurns = 0;
    p.doublesCount = 0;
    p.mood = "JAIL";
    this.canRollAgain = false;
    this.extraTurn = false;
    this.emit({ type: "move", payload: { playerId: p.id, pathTiles: [JAIL_INDEX], teleport: true } });
    this.log(p, "Bị đưa vào Nhà Tù", "JAIL");
    this.toast(`${p.name} vào tù!`, "bad");
    return true;
  }

  // ================= Xử lý ô (RESOLVING) =================
  private resolveTile(p: PlayerModel, diceSum: number, depth: number) {
    const i = p.tileIndex;
    const d = BOARD[i];
    const t = this.tiles[i];
    switch (d.kind) {
      case "PROPERTY":
      case "BEACH":
      case "TRANSPORT":
      case "UTILITY": {
        if (!t.owner) {
          this.offer = { kind: "BUY", tile: i, startLevel: 0 };
          return;
        }
        if (t.owner === p.id) {
          // Đáp lại đất mình: được xây thêm (Landmark nếu đã đủ 3 nhà)
          // vòng 1: tối đa lv2; từ vòng 2: lên lv3; đã có lv3 thì xây Landmark
          const cap = d.kind === "BEACH" ? maxLevelOf(d) : t.level >= MAX_HOUSE_LEVEL ? MAX_LEVEL : p.lap >= TAKEOVER_LAP ? MAX_HOUSE_LEVEL : FIRST_BUILD_LEVEL;
          if (!t.mortgaged && t.level < Math.min(cap, maxLevelOf(d))) this.offer = { kind: "UPGRADE", tile: i, startLevel: t.level, cap };
          return;
        }
        if (t.mortgaged) return;
        const owner = this.player(t.owner);
        if (!owner || owner.isBankrupt) return;
        const base = this.baseRent(i, diceSum);
        const fee = this.hooks.run("onCalculateFee", { player: p, tileIndex: i, fee: base }, this).fee;
        if (fee > 0) {
          this.pay(p, fee, owner.id, `Thuê ${d.name}`);
          owner.mood = "HOORAY";
          this.log(p, `Trả ${this.fmt(fee)} tiền thuê ${d.name} cho ${owner.name}`, "MONEY");
        } else if (this.weatherRentFactor(i) === 0) {
          this.log(p, `${WEATHER_NAMES[this.weather.type]} — miễn tiền thuê ${d.name}`, "WEATHER");
        }
        // Trả xong (không nợ) và chưa phải Landmark → được quyền mua lại
        // (chỉ từ vòng bàn thứ 2; sương mù: tạm cấm mua lại)
        if (p.lap >= TAKEOVER_LAP && this.debts.length === 0 && t.level < MAX_LEVEL && this.weather.type !== "SUONG_MU") this.offer = { kind: "TAKEOVER", tile: i, startLevel: t.level };
        return;
      }
      case "TAX": {
        const amount = d.taxRate ? Math.max(d.tax ?? 0, Math.round((this.netWorth(p) * d.taxRate) / 1000) * 1000) : d.tax!;
        this.pay(p, amount, null, d.name);
        this.log(p, `Nộp ${d.name} ${this.fmt(amount)}${d.taxRate ? ` (${d.taxRate * 100}% tài sản)` : ""}`, "MONEY");
        return;
      }
      case "STADIUM":
        // Sân Vận Động Trống Đồng: chọn một thành phố của mình để tổ chức lễ hội
        if (this.tiles.some((tt, k) => tt.owner === p.id && BOARD[k].kind === "PROPERTY" && !tt.mortgaged)) {
          this.offer = { kind: "FESTIVAL_PICK", tile: -1, startLevel: 0 };
          this.toast(`${p.name} tới Sân Vận Động — chọn thành phố tổ chức lễ hội!`, "good");
        } else {
          this.log(p, "Chưa có thành phố nào để tổ chức lễ hội", "SYSTEM");
        }
        return;
      case "TRAVEL":
        p.travelPending = true;
        this.log(p, "Tới Sân Bay Quốc Tế — lượt sau được bay tới ô bất kỳ", "SYSTEM");
        this.toast(`${p.name} sẽ được bay tới ô tùy chọn ở lượt sau ✈`, "good");
        return;
      case "GO":
        // Đáp đúng Xuất Phát: nâng cấp miễn phí 1 ô đất của mình
        if (this.tiles.some((tt, k) => tt.owner === p.id && BOARD[k].kind === "PROPERTY" && !tt.mortgaged && tt.level < MAX_HOUSE_LEVEL)) {
          this.offer = { kind: "FREE_UPGRADE", tile: -1, startLevel: 0 };
          this.toast(`${p.name} được xây miễn phí 1 cấp nhà!`, "good");
        }
        return;
      case "CO_HOI":
      case "KHI_TUONG":
        this.drawCard(p, depth);
        return;
      case "GO_TO_JAIL":
        this.sendToJail(p, true);
        return;
      default:
        return;
    }
  }

  /** Tổng số cấp nhà của người chơi (không tính ô dù bãi biển) */
  private houseLevels(id: string) {
    return this.tiles.reduce((s, t, i) => s + (t.owner === id && BOARD[i].kind === "PROPERTY" ? t.level : 0), 0);
  }

  /** Hệ số thời tiết áp lên tiền thuê của ô */
  weatherRentFactor(i: number): number {
    const kind = BOARD[i].kind;
    switch (this.weather.type) {
      case "KET_XE": return kind === "TRANSPORT" ? TRAFFIC_TRANSPORT_MULTIPLIER : 1;
      case "NANG_NONG": return kind === "BEACH" ? HEAT_BEACH_MULTIPLIER : 1;
      case "TRIEU_CUONG": return i >= FLOODED_TILES[0] && i <= FLOODED_TILES[1] ? 0 : 1;
      default: return 1;
    }
  }

  baseRent(i: number, diceSum: number) {
    const d = BOARD[i];
    const t = this.tiles[i];
    const owner = t.owner!;
    if (d.kind === "PROPERTY") {
      // Kiểu ZingPlay: sở hữu trọn cụm màu nhân đôi mọi cấp; Lễ Hội nhân thêm
      const group = this.ownsGroup(owner, d.group!) ? 2 : 1;
      const fest = t.festival > 0 ? t.festival : 1;
      return d.rent![t.level] * group * fest;
    }
    if (d.kind === "BEACH") {
      const count = BOARD.filter((b) => b.kind === "BEACH" && this.tiles[b.index].owner === owner).length;
      return d.rent![t.level] * 2 ** (count - 1) * (t.festival > 0 ? t.festival : 1);
    }
    if (d.kind === "TRANSPORT") {
      const count = BOARD.filter((b) => b.kind === "TRANSPORT" && this.tiles[b.index].owner === owner).length;
      return d.rent![0] * 2 ** (count - 1);
    }
    const both = BOARD.filter((b) => b.kind === "UTILITY").every((b) => this.tiles[b.index].owner === owner);
    return diceSum * RULES.utilityMultiplier[both ? 1 : 0];
  }

  // ================= Thẻ bài (onCardExecute) =================
  private drawCard(p: PlayerModel, depth: number) {
    const id = this.deck.shift();
    if (!id) return;
    this.deck.push(id);
    const card = CARDS.find((c) => c.id === id)!;
    const before = p.money;
    const announce = (moneyDelta: number) =>
      this.emit({ type: "card_drawn", payload: { playerId: p.id, deckType: card.deck, cardId: card.id, title: card.title, memeText: card.memeText, desc: card.desc, art: card.art, moneyDelta } });
    // Phát sự kiện trước để client lật thẻ, rồi mới diễn hiệu ứng
    const idx = this.events.length;
    this.log(p, `Rút thẻ ${card.deck === "CO_HOI" ? "Cơ Hội" : "Khí Tượng"}: ${card.title}`, "CARD");
    this.executeCard(p, card, depth);
    announce(p.money - before);
    // đưa card_drawn lên trước các sự kiện phát sinh từ thẻ
    const ev = this.events.pop()!;
    this.events.splice(idx, 0, ev);
  }

  private executeCard(p: PlayerModel, card: CardDef, depth: number) {
    const e = card.effect;
    switch (e.type) {
      case "MONEY":
        if (e.amount >= 0) {
          p.money += e.amount;
          p.mood = "HOORAY";
        } else this.pay(p, -e.amount, null, card.title);
        break;
      case "FINE": {
        const ctx = this.hooks.run("onBeforePayFine", { player: p, amount: e.amount, jail: !!e.jailIfNoHelmet }, this);
        if (ctx.jail) this.sendToJail(p, false);
        else if (ctx.amount > 0) {
          this.pay(p, ctx.amount, null, card.title);
          this.log(p, `Nộp phạt ${this.fmt(ctx.amount)}`, "MONEY");
        }
        break;
      }
      case "GO_TO_JAIL":
        this.sendToJail(p, false);
        break;
      case "MOVE_TO": {
        const steps = (e.tile - p.tileIndex + BOARD_SIZE) % BOARD_SIZE;
        const { path } = this.moveForward(p, steps, true);
        this.emit({ type: "move", payload: { playerId: p.id, pathTiles: path, teleport: false } });
        if (depth < 2) this.resolveTile(p, 7, depth + 1);
        break;
      }
      case "MOVE_BY": {
        const path = e.steps >= 0 ? this.moveForward(p, e.steps, true).path : this.moveBackward(p, -e.steps);
        this.emit({ type: "move", payload: { playerId: p.id, pathTiles: path, teleport: false } });
        if (depth < 2) this.resolveTile(p, 7, depth + 1);
        break;
      }
      case "EXTRA_TURN":
        this.extraTurn = true;
        p.mood = "HOORAY";
        break;
      case "SKIP_TURNS":
        p.skipTurns += e.turns;
        break;
      case "GIVE_ITEM": {
        const it = this.giveItem(p, e.item);
        this.log(p, it ? `Nhận vật phẩm ${ITEMS[it].name}` : "Túi đồ đầy, không nhận thêm được", "ITEM");
        break;
      }
      case "WEATHER":
        this.weather = { type: e.weather, rounds: e.rounds };
        this.log(p, `${WEATHER_NAMES[e.weather]} trong ${e.rounds} vòng`, "WEATHER");
        break;
      case "STORM":
        for (const o of this.activePlayers()) {
          const houses = this.tiles.map((t, i) => ({ t, i })).filter(({ t, i }) => BOARD[i].kind === "PROPERTY" && t.owner === o.id && t.level > 0 && t.level < MAX_LEVEL);
          if (houses.length === 0) continue;
          const hit = houses[this.rng.int(0, houses.length)];
          hit.t.level--;
          if (o.id !== p.id) o.mood = "SAD";
          this.log(o, `Bão tốc mái ${BOARD[hit.i].name}, còn ${LEVEL_NAMES[hit.t.level]}`, "WEATHER");
        }
        break;
      case "HAIL":
        for (const o of this.activePlayers()) {
          const levels = this.houseLevels(o.id);
          if (levels === 0) continue;
          // người không tới lượt thì không thể thanh lý → chỉ trả trong số tiền đang có
          const cost = o.id === p.id ? levels * e.amount : Math.min(levels * e.amount, Math.max(0, o.money));
          if (o.id === p.id) this.pay(p, cost, null, card.title);
          else o.money -= cost;
          this.log(o, `Sửa mái sau mưa đá: ${this.fmt(cost)}`, "WEATHER");
        }
        break;
      case "LIGHTNING": {
        const rich = this.activePlayers().reduce((a, b) => (b.money > a.money ? b : a));
        const loss = Math.round((Math.max(0, rich.money) * e.rate) / 1000) * 1000;
        rich.money -= loss;
        if (rich.id !== p.id) rich.mood = "SAD";
        this.log(rich, `Bị sét đánh, mất ${this.fmt(loss)}`, "WEATHER");
        this.toast(`⚡ ${rich.name} bị sét đánh, mất ${this.fmt(loss)}!`, "bad");
        break;
      }
      case "CLEAR_SKY":
        this.weather = { type: "NONE", rounds: 0 };
        p.money += e.amount;
        p.mood = "HOORAY";
        break;
      case "COMPENSATION": {
        const built = this.tiles
          .map((t, i) => ({ t, i }))
          .filter(({ t, i }) => BOARD[i].kind === "PROPERTY" && t.owner === p.id && t.level > 0)
          .sort((a, b) => b.t.level - a.t.level || (BOARD[b.i].price ?? 0) - (BOARD[a.i].price ?? 0));
        if (built.length === 0) {
          this.log(p, "Không có nhà nào bị giải tỏa", "CARD");
          break;
        }
        const { t, i } = built[0];
        const comp = (BOARD[i].price ?? 0) * 2;
        t.level = 0;
        p.money += comp;
        p.mood = "HOORAY";
        this.log(p, `${BOARD[i].name} bị giải tỏa, nhận đền bù ${this.fmt(comp)}`, "PROPERTY");
        break;
      }
      case "MARKET": {
        const owned = this.tiles.map((t, i) => ({ t, i })).filter(({ t, i }) => t.owner === p.id && !t.mortgaged && BOARD[i].kind === "PROPERTY");
        if (owned.length === 0) {
          this.log(p, "Chưa có đất để họp chợ", "CARD");
          break;
        }
        const pick = owned[this.rng.int(0, owned.length)];
        pick.t.marketRounds = RULES.marketRounds;
        this.log(p, `Họp chợ vỉa hè tại ${BOARD[pick.i].name} trong ${RULES.marketRounds} vòng`, "CARD");
        break;
      }
      case "COLLECT_FROM_ALL":
        for (const o of this.activePlayers()) {
          if (o.id === p.id) continue;
          const amt = Math.min(e.amount, Math.max(0, o.money));
          o.money -= amt;
          p.money += amt;
        }
        p.mood = "HOORAY";
        break;
      case "FESTIVAL": {
        const own = this.tiles
          .map((t, i) => ({ t, i }))
          .filter(({ t, i }) => t.owner === p.id && !t.mortgaged && BOARD[i].kind === "PROPERTY")
          .sort((a, b) => BOARD[b.i].rent![b.t.level] - BOARD[a.i].rent![a.t.level]);
        if (own.length === 0) {
          this.log(p, "Chưa có đất để tổ chức Lễ Hội", "CARD");
          break;
        }
        // ưu tiên thành phố đang có lễ hội (tăng tiếp hệ số)
        const cur = own.find(({ t }) => t.festival > 0);
        this.hostFestival(p, (cur ?? own[0]).i);
        break;
      }
      case "PAY_PER_LEVEL": {
        const levels = this.houseLevels(p.id);
        if (levels > 0) this.pay(p, levels * e.amount, null, card.title);
        break;
      }
    }
  }

  // ================= ACTION: mua / xây / thế chấp =================
  buy(id: string, level?: number): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase !== "ACTION" || this.pendingBuy === null) return fail("Không có ô nào để mua");
    const p = this.current!;
    const i = this.pendingBuy;
    const d = BOARD[i];
    if (p.money < d.price!) return fail("Không đủ tiền");
    p.money -= d.price!;
    this.tiles[i].owner = p.id;
    // Mua xong được xây nhà ngay trên ô này (tối đa 3 nhà)
    this.offer = d.kind === "PROPERTY" ? { kind: "UPGRADE", tile: i, startLevel: 0, cap: FIRST_BUILD_LEVEL } : null;
    p.mood = "HOORAY";
    this.log(p, `Đã mua ${d.name} giá ${this.fmt(d.price!)}`, "PROPERTY");
    this.checkMonopoly(p);
    // Mua kèm nhà ngay trong một lần (chọn loại nhà ở hộp thoại mua)
    if (level && level > 0 && this.phase === "ACTION" && this.offer?.kind === "UPGRADE") this.buildTo(p, i, Math.min(level, MAX_HOUSE_LEVEL));
    // đã chọn cấp ngay lúc mua thì không hỏi lại
    if (level !== undefined) this.offer = null;
    this.version++;
    return OK;
  }

  /** Xây liên tiếp tới cấp `target` trên ô đang được xây (dừng khi hết tiền / chạm trần) */
  private buildTo(p: PlayerModel, tile: number, target: number) {
    let r: ActionResult = OK;
    while (r.ok && this.tiles[tile].level < target && this.offer?.kind === "UPGRADE") r = this.upgrade(p.id, tile);
    return r;
  }

  /** Tổ chức lễ hội: cùng thành phố thì hệ số tăng dần (×3 → ×4 → ×6 → ×10 → ×20), thành phố khác thì làm lại từ đầu */
  hostFestival(p: PlayerModel, tile: number) {
    const t = this.tiles[tile];
    const steps = RULES.festivalSteps;
    let mult: number;
    if (t.festival > 0) {
      const k = steps.indexOf(t.festival);
      mult = steps[Math.min(steps.length - 1, k < 0 ? 0 : k + 1)];
    } else {
      for (const o of this.tiles) if (o.owner === p.id) o.festival = 0;
      mult = steps[0];
    }
    t.festival = mult;
    p.mood = "HOORAY";
    this.log(p, `Tổ chức Lễ Hội tại ${BOARD[tile].name} — tiền thuê ×${mult}`, "PROPERTY");
    this.toast(`🎉 Lễ hội ${BOARD[tile].name}: tiền thuê ×${mult}!`, "good");
  }

  /** Chọn thành phố tổ chức lễ hội (sau khi dừng ở Sân Vận Động) */
  festival(id: string, tile: number): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase !== "ACTION" || this.offer?.kind !== "FESTIVAL_PICK") return fail("Không có lễ hội để tổ chức");
    if (!Number.isInteger(tile) || tile < 0 || tile >= BOARD_SIZE) return fail("Ô không hợp lệ");
    const t = this.tiles[tile];
    if (t.owner !== id || BOARD[tile].kind !== "PROPERTY") return fail("Chọn một thành phố của bạn");
    if (t.mortgaged) return fail("Thành phố đang thế chấp");
    this.hostFestival(this.current!, tile);
    this.offer = null;
    this.version++;
    return OK;
  }

  /** Mua lại đất đối thủ (không áp dụng với Landmark) */
  takeover(id: string): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase !== "ACTION" || this.offer?.kind !== "TAKEOVER") return fail("Không có ô nào để mua lại");
    const p = this.current!;
    const i = this.offer.tile;
    const d = BOARD[i];
    const t = this.tiles[i];
    const owner = t.owner ? this.player(t.owner) : undefined;
    if (!owner || owner.id === p.id || t.level >= MAX_LEVEL) return fail("Không thể mua lại ô này");
    const cost = this.takeoverCost(i);
    if (p.money < cost) return fail("Không đủ tiền mua lại");
    p.money -= cost;
    owner.money += cost;
    t.owner = p.id;
    t.festival = 0;
    owner.mood = "SAD";
    p.mood = "HOORAY";
    // mua lại xong được xây tiếp tới lv3 (bãi biển: lần sau dừng lại mới được cắm ô dù)
    this.offer = d.kind === "PROPERTY" && t.level < MAX_HOUSE_LEVEL ? { kind: "UPGRADE", tile: i, startLevel: t.level, cap: MAX_HOUSE_LEVEL } : null;
    this.log(p, `Mua lại ${d.name} của ${owner.name} giá ${this.fmt(cost)}`, "PROPERTY");
    this.toast(`${p.name} mua lại ${d.name} của ${owner.name}!`, "info");
    this.checkMonopoly(p);
    this.version++;
    return OK;
  }

  /** Bỏ qua lựa chọn đang mở (không mua / không xây / không mua lại) */
  skipBuy(id: string): ActionResult {
    if (!this.isTurnOf(id) || this.phase !== "ACTION") return fail("Không hợp lệ");
    this.offer = null;
    this.version++;
    return OK;
  }

  private ownTileCheck(id: string, tile: number, phases: Phase[]): ActionResult | null {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (!phases.includes(this.phase)) return fail("Không thể thực hiện lúc này");
    if (!Number.isInteger(tile) || tile < 0 || tile >= BOARD_SIZE) return fail("Ô không hợp lệ");
    if (this.tiles[tile].owner !== id) return fail("Bạn không sở hữu ô này");
    return null;
  }

  /** Xây tới cấp chỉ định (menu chọn loại nhà) */
  upgradeTo(id: string, tile: number, target: number): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.offer?.kind === "FREE_UPGRADE") return this.upgrade(id, tile);
    if (!Number.isInteger(target) || target <= this.tiles[tile]?.level) return fail("Chọn loại nhà cao hơn hiện tại");
    const o = this.offer;
    if (!o || o.kind !== "UPGRADE" || o.tile !== tile) return fail("Chỉ xây được trên ô vừa dừng chân");
    const d = BOARD[tile];
    let cost = 0;
    for (let lv = this.tiles[tile].level + 1; lv <= target; lv++) cost += levelCost(d, lv);
    if (target > this.maxBuildLevel(o)) return fail("Chưa xây được cấp này");
    if (this.current!.money < cost) return fail("Không đủ tiền xây");
    return this.buildTo(this.current!, tile, target);
  }

  upgrade(id: string, tile: number): ActionResult {
    const err = this.ownTileCheck(id, tile, ["AWAIT_ROLL", "ACTION"]);
    if (err) return err;
    const p = this.current!;
    const d = BOARD[tile];
    const t = this.tiles[tile];
    if (maxLevelOf(d) === 0) return fail("Ô này không xây được");
    if (t.mortgaged) return fail("Ô đang thế chấp");
    // Kiểu ZingPlay: chỉ xây khi vừa đáp/mua ô đó, hoặc được xây miễn phí ở Xuất Phát
    const o = this.offer;
    const free = o?.kind === "FREE_UPGRADE";
    if (free && d.kind !== "PROPERTY") return fail("Chỉ xây nhà miễn phí trên đất thành phố");
    if (!o || this.phase !== "ACTION" || (!free && (o.kind !== "UPGRADE" || o.tile !== tile))) return fail("Chỉ xây được trên ô vừa dừng chân");
    const cap = free ? MAX_HOUSE_LEVEL : this.maxBuildLevel(o);
    if (t.level >= cap) return fail(t.level >= MAX_LEVEL ? "Đã là Landmark" : t.level >= MAX_HOUSE_LEVEL ? "Đã lên Lv3 — lần sau dừng ở đây để xây Landmark" : cap === FIRST_BUILD_LEVEL ? "Lần đầu chỉ xây tới Lv2 — vòng sau quay lại để lên Lv3" : "Đã đạt cấp tối đa");
    const cost = free ? 0 : levelCost(d, t.level + 1);
    if (p.money < cost) return fail("Không đủ tiền xây");
    p.money -= cost;
    t.level++;
    p.mood = "HOORAY";
    if (free || t.level >= cap) this.offer = null;
    this.log(p, `${free ? "Xây miễn phí" : "Nâng cấp"} ${d.name} lên ${levelName(d, t.level)}`, "PROPERTY");
    if (t.level === MAX_LEVEL) this.toast(`${p.name} xây LANDMARK tại ${d.name}!`, "good");
    this.version++;
    return OK;
  }

  sellHouse(id: string, tile: number): ActionResult {
    const err = this.ownTileCheck(id, tile, ["AWAIT_ROLL", "ACTION", "LIQUIDATE"]);
    if (err) return err;
    const p = this.current!;
    const d = BOARD[tile];
    const t = this.tiles[tile];
    if (t.level <= 0) return fail("Ô này chưa có gì để bán");
    const refund = Math.floor(levelCost(d, t.level) * RULES.sellHouseRate);
    t.level--;
    p.money += refund;
    this.log(p, `${d.kind === "BEACH" ? "Bán ô dù" : "Bán bớt nhà"} ở ${d.name}, thu ${this.fmt(refund)}`, "PROPERTY");
    this.afterLiquidation();
    this.version++;
    return OK;
  }

  mortgage(id: string, tile: number): ActionResult {
    const err = this.ownTileCheck(id, tile, ["AWAIT_ROLL", "ACTION", "LIQUIDATE"]);
    if (err) return err;
    const p = this.current!;
    const d = BOARD[tile];
    const t = this.tiles[tile];
    if (t.mortgaged) return fail("Ô đã thế chấp");
    if (t.level > 0) return fail("Phải bán hết nhà trước khi thế chấp");
    t.mortgaged = true;
    t.festival = 0;
    const v = Math.floor(d.price! * RULES.mortgageRate);
    p.money += v;
    this.log(p, `Thế chấp ${d.name}, nhận ${this.fmt(v)}`, "PROPERTY");
    this.afterLiquidation();
    this.version++;
    return OK;
  }

  unmortgage(id: string, tile: number): ActionResult {
    const err = this.ownTileCheck(id, tile, ["AWAIT_ROLL", "ACTION"]);
    if (err) return err;
    const p = this.current!;
    const d = BOARD[tile];
    const t = this.tiles[tile];
    if (!t.mortgaged) return fail("Ô chưa thế chấp");
    const cost = Math.ceil(d.price! * RULES.unmortgageRate);
    if (p.money < cost) return fail("Không đủ tiền chuộc");
    p.money -= cost;
    t.mortgaged = false;
    this.log(p, `Chuộc lại ${d.name} (${this.fmt(cost)})`, "PROPERTY");
    this.version++;
    return OK;
  }

  /** LIQUIDATE: trả dần các khoản nợ khi đủ tiền */
  private afterLiquidation() {
    if (this.phase !== "LIQUIDATE") return;
    const p = this.current!;
    while (this.debts.length > 0 && p.money >= this.debts[0].amount) {
      const d = this.debts.shift()!;
      p.money -= d.amount;
      const c = d.creditor ? this.player(d.creditor) : undefined;
      if (c) c.money += d.amount;
      this.log(p, `Đã trả nợ ${this.fmt(d.amount)} (${d.reason})`, "MONEY");
    }
    if (this.debts.length === 0) this.phase = "ACTION";
  }

  /** Còn tài sản nào để thanh lý không? */
  hasLiquidatableAssets(id: string) {
    return this.tiles.some((t) => t.owner === id && (t.level > 0 || !t.mortgaged));
  }

  // ================= Vật phẩm chủ động =================
  useItem(id: string, item: string, targetTile?: number): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (!["AWAIT_ROLL", "ACTION"].includes(this.phase)) return fail("Không thể dùng vật phẩm lúc này");
    const p = this.current!;
    if (!(item in ITEMS)) return fail("Vật phẩm không tồn tại");
    const it = item as ItemId;
    if (!p.items.includes(it)) return fail("Bạn không có vật phẩm này");
    switch (it) {
      case "LO_COT": {
        if (typeof targetTile !== "number" || !Number.isInteger(targetTile) || targetTile < 0 || targetTile >= BOARD_SIZE) return fail("Chọn ô để đặt Lô cốt");
        const kind = BOARD[targetTile].kind;
        if (kind === "GO" || kind === "JAIL" || kind === "GO_TO_JAIL" || kind === "STADIUM" || kind === "TRAVEL") return fail("Không đặt Lô cốt ở ô góc");
        if (this.tiles[targetTile].hasBarrier) return fail("Ô đã có Lô cốt");
        if (this.players.some((o) => !o.isBankrupt && o.tileIndex === targetTile)) return fail("Đang có người đứng ở ô này");
        this.consumeItem(p, it);
        this.tiles[targetTile].hasBarrier = true;
        this.log(p, `Dựng Lô cốt tại ${BOARD[targetTile].name}`, "ITEM");
        break;
      }
      case "QUAT_NAN":
        if (this.weather.type === "NONE") return fail("Trời đang đẹp, không cần quạt");
        this.consumeItem(p, it);
        this.log(p, `Phe phẩy quạt nan xua tan ${WEATHER_NAMES[this.weather.type]}`, "WEATHER");
        this.weather = { type: "NONE", rounds: 0 };
        break;
      case "CHIA_KHOA":
        if (!p.inJail || this.phase !== "AWAIT_ROLL") return fail("Chỉ dùng khi đang ngồi tù, trước khi tung");
        this.consumeItem(p, it);
        p.inJail = false;
        p.jailTurns = 0;
        p.mood = "HOORAY";
        this.log(p, "Mở khóa ra tù!", "JAIL");
        break;
      case "VE_XE_OM":
        return fail("Dùng Vé xe ôm khi tung xúc xắc (roll_dice)");
      default:
        return fail("Vật phẩm này tự kích hoạt khi bị phạt");
    }
    this.version++;
    return OK;
  }

  payBail(id: string): ActionResult {
    if (!this.isTurnOf(id) || this.phase !== "AWAIT_ROLL") return fail("Không hợp lệ");
    const p = this.current!;
    if (!p.inJail) return fail("Bạn không ở trong tù");
    if (p.money < RULES.bail) return fail("Không đủ tiền nộp phạt");
    p.money -= RULES.bail;
    p.inJail = false;
    p.jailTurns = 0;
    p.mood = "IDLE";
    this.log(p, `Nộp ${this.fmt(RULES.bail)} ra tù`, "JAIL");
    this.version++;
    return OK;
  }

  // ================= Kết thúc lượt / phá sản =================
  endTurn(id: string): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase === "LIQUIDATE") return fail("Phải trả hết nợ trước");
    if (this.phase !== "ACTION") return fail("Không thể kết thúc lượt lúc này");
    const p = this.current!;
    this.offer = null;
    if ((this.canRollAgain || this.extraTurn) && !p.inJail) {
      this.log(p, this.extraTurn ? "Được đi tiếp!" : "Tung đôi — được tung tiếp!", "SYSTEM");
      this.canRollAgain = false;
      this.extraTurn = false;
      this.phase = "AWAIT_ROLL";
    } else {
      this.advanceTurn();
    }
    this.version++;
    return OK;
  }

  declareBankrupt(id: string): ActionResult {
    if (!this.isTurnOf(id)) return fail("Chưa tới lượt của bạn");
    if (this.phase !== "LIQUIDATE") return fail("Chỉ tuyên bố phá sản khi đang nợ");
    this.bankrupt(this.current!);
    this.version++;
    return OK;
  }

  private bankrupt(p: PlayerModel) {
    const creditorId = this.debts.find((d) => d.creditor)?.creditor ?? null;
    const creditor = creditorId ? this.player(creditorId) : undefined;
    this.debts = [];
    p.isBankrupt = true;
    p.mood = "SAD";
    p.items = [];
    if (creditor && p.money > 0) creditor.money += p.money;
    p.money = 0;
    this.tiles.forEach((t) => {
      if (t.owner !== p.id) return;
      t.level = 0;
      t.marketRounds = 0;
      t.festival = 0;
      if (creditor) t.owner = creditor.id;
      else {
        t.owner = null;
        t.mortgaged = false;
      }
    });
    this.bankruptOrder.push(p.id);
    this.log(p, `PHÁ SẢN rồi!${creditor ? ` Tài sản về tay ${creditor.name}` : ""}`, "SYSTEM");
    this.toast(`${p.name} PHÁ SẢN rồi!`, "bad");
    if (this.activePlayers().length <= 1) {
      this.finishGame(this.activePlayers()[0]?.id ?? null, "LAST_STANDING");
      return;
    }
    if (creditor) this.checkMonopoly(creditor);
    if ((this.phase as Phase) === "GAME_OVER") return;
    if (this.current?.id === p.id) this.advanceTurn();
  }

  /** Người chơi rời phòng hẳn giữa ván: giao cho Bot (autopilot) đánh thay */
  setAutoPilot(id: string, on: boolean) {
    const p = this.player(id);
    if (p) p.isAutoPilot = on;
  }

  private endByNetWorth() {
    const alive = this.activePlayers().sort((a, b) => this.netWorth(b) - this.netWorth(a));
    this.log(null, `Hết ${this.maxRounds} vòng — xếp hạng theo tổng tài sản`, "SYSTEM");
    this.finishGame(alive[0]?.id ?? null, "NET_WORTH", alive.map((p) => p.id));
  }

  /** Thắng độc quyền: 3 cụm màu, trọn một cạnh bàn, hoặc cả 3 bến xe/ga */
  monopolyOf(playerId: string): WinReason | null {
    const owns = (i: number) => this.tiles[i].owner === playerId;
    const groups = [...new Set(BOARD.filter((b) => b.group).map((b) => b.group!))];
    if (groups.filter((g) => this.ownsGroup(playerId, g)).length >= RULES.monopolyGroups) return "MONOPOLY_GROUPS";
    for (const [a, b] of SIDES) {
      const buyable = BOARD.slice(a, b + 1).filter((d) => d.price);
      if (buyable.every((d) => owns(d.index))) return "MONOPOLY_SIDE";
    }
    if (BOARD.filter((b) => b.kind === "TRANSPORT").every((b) => owns(b.index))) return "MONOPOLY_TRANSPORT";
    if (BOARD.filter((b) => b.kind === "BEACH").every((b) => owns(b.index))) return "MONOPOLY_BEACH";
    return null;
  }

  private checkMonopoly(p: PlayerModel) {
    if (this.phase === "GAME_OVER" || p.isBankrupt) return;
    const reason = this.monopolyOf(p.id);
    if (!reason) return;
    const others = this.activePlayers().filter((o) => o.id !== p.id).sort((a, b) => this.netWorth(b) - this.netWorth(a));
    const label = { MONOPOLY_GROUPS: "độc quyền 3 cụm màu", MONOPOLY_SIDE: "độc quyền trọn một hàng", MONOPOLY_TRANSPORT: "độc quyền 3 bến xe", MONOPOLY_BEACH: "độc quyền 4 bãi biển" }[reason as "MONOPOLY_SIDE"];
    this.log(p, `THẮNG ĐỘC QUYỀN — ${label}!`, "SYSTEM");
    this.finishGame(p.id, reason, [p.id, ...others.map((o) => o.id)]);
  }

  private finishGame(winnerId: string | null, reason: WinReason, aliveOrder?: string[]) {
    this.phase = "GAME_OVER";
    this.winnerId = winnerId;
    this.winReason = reason;
    this.offer = null;
    const alive = aliveOrder ?? (winnerId ? [winnerId] : []);
    this.ranking = [...alive, ...[...this.bankruptOrder].reverse()];
    const w = winnerId ? this.player(winnerId) : undefined;
    if (w) w.mood = "HOORAY";
    this.log(w ?? null, w ? `${w.name} trở thành TỶ PHÚ!` : "Ván đấu kết thúc", "SYSTEM");
    this.emit({ type: "game_over", payload: { winnerId, ranking: this.ranking, reason } });
  }

  /** Chi phí của bước kế tiếp trong lựa chọn đang mở (mua / xây 1 cấp / mua lại) */
  offerCost(o: Offer) {
    if (o.kind === "BUY") return BOARD[o.tile].price ?? 0;
    if (o.kind === "TAKEOVER") return this.takeoverCost(o.tile);
    if (o.kind === "FREE_UPGRADE" || o.kind === "FESTIVAL_PICK" || o.tile < 0) return 0;
    const t = this.tiles[o.tile];
    return t.level < maxLevelOf(BOARD[o.tile]) ? levelCost(BOARD[o.tile], t.level + 1) : 0;
  }

  // ================= Snapshot gửi client =================
  snapshot(forPlayerId?: string) {
    const me = forPlayerId ? this.player(forPlayerId) : undefined;
    return {
      phase: this.phase,
      currentTurn: this.current?.id ?? "",
      round: this.round,
      maxRounds: this.maxRounds,
      weather: { ...this.weather },
      pendingBuy: this.pendingBuy ?? -1,
      offer: this.offer ? { ...this.offer, cost: this.offerCost(this.offer), maxLevel: this.offer.kind === "FREE_UPGRADE" ? MAX_HOUSE_LEVEL : this.maxBuildLevel(this.offer) } : null,
      winReason: this.winReason ?? "",
      debt: this.debtTotal(),
      canRollAgain: this.canRollAgain || this.extraTurn,
      lastDice: this.lastDice,
      winnerId: this.winnerId ?? "",
      ranking: this.ranking,
      players: this.players.map((p) => ({
        id: p.id, name: p.name, character: p.character, color: p.color, money: p.money, tileIndex: p.tileIndex,
        inJail: p.inJail, jailTurns: p.jailTurns, skipTurns: p.skipTurns, isBankrupt: p.isBankrupt,
        isBot: p.isBot, isAutoPilot: p.isAutoPilot, connected: p.connected, itemCount: p.items.length,
        mood: p.mood, netWorth: this.netWorth(p), travelPending: p.travelPending, lap: p.lap,
      })),
      // rent: tiền thuê hiện tại (đã tính cụm màu, lễ hội, số bến/biển) để client hiện trên ô
      tiles: this.tiles.map((t, i) => ({ ...t, rent: t.owner && !t.mortgaged ? this.baseRent(i, 7) * this.weatherRentFactor(i) : 0 })),
      logs: this.logs.slice(-20),
      // Cô lập bài ẩn: chỉ chủ sở hữu nhận danh sách vật phẩm của mình
      myItems: me ? [...me.items] : [],
    };
  }
}
