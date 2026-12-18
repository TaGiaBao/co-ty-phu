// Bàn cờ 40 ô (đồ thị vòng 0..39). Giá tính bằng VND.
// Sửa file này để đổi tên ô/giá; client nhận danh sách qua message "board".

export type TileKind =
  | "GO" | "PROPERTY" | "TRANSPORT" | "UTILITY" | "TAX"
  | "CO_HOI" | "KHI_TUONG" | "JAIL" | "GO_TO_JAIL" | "FREE" | "TRAVEL" | "BEACH" | "STADIUM";

export interface TileDef {
  index: number;
  kind: TileKind;
  name: string;
  /** Nhóm màu (chỉ PROPERTY) */
  group?: string;
  price?: number;
  /** Tiền thuê theo cấp: [đất trống, nhà cấp 4, nhà ống, chung cư mini, Landmark] */
  rent?: number[];
  /** Chi phí xây mỗi cấp */
  buildCost?: number;
  /** Số tiền thuế cố định (TAX) */
  tax?: number;
  /** Thuế theo % tổng tài sản (TAX) — kiểu Cờ Tỷ Phú ZingPlay */
  taxRate?: number;
}

const K = 1000;

/**
 * Giá thành phố tăng dần theo chiều kim đồng hồ (thứ tự 0 → 39), từ 600k tới 4tr.
 * Tiền thuê & phí xây suy ra từ thứ hạng k (0..21) để mọi ô sau luôn đắt hơn ô trước.
 */
const CITY_COUNT = 22;
/** Hệ số tiền thuê toàn bàn (cân bằng tốc độ ván — xem tools/balance_sim.ts) */
const RENT_SCALE = Number(process.env.CTP_RENT_SCALE ?? 1.3);
let cityRank = 0;
function p(index: number, name: string, group: string): TileDef {
  const k = cityRank++;
  const f = k / (CITY_COUNT - 1);
  const price = Math.round((600 + f * 3400) / 50) * 50;
  // tỉ lệ thuê/giá: thành phố rẻ ~ [6.7%, 33%, 100%, 300%], thành phố đắt ~ [12.5%, 50%, 150%, 350%]
  const lo = [0.067, 0.333, 1.0, 3.0];
  const hi = [0.125, 0.5, 1.5, 3.5];
  const rent = lo.map((r, i) => Math.round((price * (r + (hi[i] - r) * f) * RENT_SCALE) / 10) * 10);
  rent.push(Math.round(rent[3] * 1.6 / 10) * 10); // cấp 4 = Landmark
  const buildCost = Math.max(500, Math.round((price * (0.8 - 0.3 * f)) / 100) * 100);
  return { index, kind: "PROPERTY", name, group, price: price * K, rent: rent.map((x) => x * K), buildCost: buildCost * K };
}

function beach(index: number, name: string): TileDef {
  // lần đầu dừng (mua): chỉ cắm cờ; lần sau dừng lại bãi của mình: cắm ô dù, tiền thuê gấp đôi
  return { index, kind: "BEACH", name, price: 2000 * K, rent: [300 * K, 600 * K], buildCost: 1000 * K };
}

// Mỗi góc bàn cờ có một ô Cơ Hội ngay gần đó (2, 12, 22, 32); cả bàn chỉ có một ô Thuế (38).
// Mỗi dãy có đúng một bãi biển (7, 17, 24, 33); sở hữu đủ 4 bãi là thắng ngay.
export const BOARD: TileDef[] = [
  { index: 0, kind: "GO", name: "Xuất Phát" },
  p(1, "Đường Nguyễn Huệ", "HONG"),
  { index: 2, kind: "CO_HOI", name: "Cơ Hội" },
  p(3, "Đường Đồng Khởi", "HONG"),
  { index: 4, kind: "UTILITY", name: "Thủy Điện Trị An", price: 1500 * K },
  { index: 5, kind: "TRANSPORT", name: "Bến Xe Miền Đông", price: 2000 * K, rent: [250 * K] },
  p(6, "Đường Lê Lợi", "CAM"),
  beach(7, "Biển Vũng Tàu"),
  p(8, "Đường Phạm Ngũ Lão", "CAM"),
  p(9, "Phố Bùi Viện", "CAM"),
  { index: 10, kind: "JAIL", name: "Nhà Tù / Thăm Nuôi" },
  p(11, "Đường Bạch Đằng (Đà Nẵng)", "NAU"),
  { index: 12, kind: "CO_HOI", name: "Cơ Hội" },
  p(13, "Đường Trần Phú (Nha Trang)", "NAU"),
  p(14, "Đường Hùng Vương (Huế)", "NAU"),
  { index: 15, kind: "TRANSPORT", name: "Ga Đà Nẵng", price: 2000 * K, rent: [250 * K] },
  p(16, "Phố Cổ Hội An", "TIM"),
  beach(17, "Biển Mỹ Khê"),
  p(18, "Đại Nội Huế", "TIM"),
  p(19, "Lăng Khải Định", "TIM"),
  { index: 20, kind: "STADIUM", name: "Sân Vận Động Trống Đồng" },
  p(21, "Đường Trần Hưng Đạo", "XANH_LA"),
  { index: 22, kind: "CO_HOI", name: "Cơ Hội" },
  p(23, "Đường Nguyễn Du", "XANH_LA"),
  beach(24, "Biển Sầm Sơn"),
  { index: 25, kind: "TRANSPORT", name: "Bến Xe Mỹ Đình", price: 2000 * K, rent: [250 * K] },
  p(26, "Phố Hàng Ngang", "XANH_DUONG"),
  p(27, "Phố Hàng Đào", "XANH_DUONG"),
  { index: 28, kind: "UTILITY", name: "Cấp Nước", price: 1500 * K },
  p(29, "Phố Hàng Bông", "XANH_DUONG"),
  { index: 30, kind: "TRAVEL", name: "Sân Bay Quốc Tế" },
  p(31, "Vịnh Hạ Long", "DO"),
  { index: 32, kind: "CO_HOI", name: "Cơ Hội" },
  beach(33, "Biển Phú Quốc"),
  p(34, "Hồ Gươm (Tháp Rùa)", "DO"),
  p(35, "Lăng Bác", "DO"),
  p(36, "Nhà Thờ Đức Bà", "VANG"),
  p(37, "Chợ Bến Thành", "VANG"),
  { index: 38, kind: "TAX", name: "Thuế", tax: 500 * K, taxRate: 0.1 },
  p(39, "Landmark 81", "VANG"),
];

export const BOARD_SIZE = BOARD.length;
export const JAIL_INDEX = 10;
/** Cấp 1..3 = nhà; cấp 4 = Landmark */
export const MAX_HOUSE_LEVEL = 3;
/** Lần đầu đáp ô (mua đất) chỉ xây tới lv2; lv3 phải đợi từ vòng bàn thứ 2 */
export const FIRST_BUILD_LEVEL = 2;
/** Từ vòng bàn này mới được mua lại đất đối thủ và xây lv3 */
export const TAKEOVER_LAP = 2;
export const MAX_LEVEL = 4;
export const LEVEL_NAMES = ["Đất trống", "Lv1 Nhà cấp 4", "Lv2 Nhà ống", "Lv3 Chung cư", "Landmark"];
/** Bãi biển: level 0 = cắm cờ (vừa mua), level 1 = cắm ô dù */
export const BEACH_LEVEL_NAMES = ["Cắm cờ", "Cắm ô dù"];
export const BEACH_MAX_LEVEL = 1;
/** Cấp cao nhất của một ô (0 = không nâng cấp được) */
export function maxLevelOf(def: TileDef) {
  return def.kind === "PROPERTY" ? MAX_LEVEL : def.kind === "BEACH" ? BEACH_MAX_LEVEL : 0;
}
export function levelName(def: TileDef, level: number) {
  return (def.kind === "BEACH" ? BEACH_LEVEL_NAMES : LEVEL_NAMES)[level];
}
export const TRAVEL_INDEX = 30;
export const STADIUM_INDEX = 20;
/** Các cạnh bàn cờ (độc quyền 1 hàng = sở hữu mọi ô mua được trên một cạnh) */
export const SIDES = [[1, 9], [11, 19], [21, 29], [31, 39]] as const;

export const RULES = {
  startMoney: 15_000 * K,
  goSalary: Number(process.env.CTP_SALARY ?? 1_500) * K,
  bail: 500 * K,
  maxJailTurns: 3,
  /** Tiền điện/nước = tổng xúc xắc × hệ số (×10 nếu sở hữu cả 2) */
  utilityMultiplier: [40 * K, 100 * K],
  mortgageRate: 0.5,
  unmortgageRate: 0.55,
  sellHouseRate: 0.5,
  maxItems: 5,
  startItems: 2,
  /** Ván đấu kết thúc khi đủ số vòng (0 = không giới hạn); thắng theo tổng tài sản */
  maxRounds: 30,
  /** Bù lợi thế đi trước: người đi thứ k (0-based) được thêm k × seatBonus tiền khởi đầu */
  seatBonus: Number(process.env.CTP_SEAT ?? 900) * K,
  marketFee: 200 * K,
  marketRounds: 3,
  // ---- Luật kiểu Cờ Tỷ Phú ZingPlay ----
  /** Mua lại đất đối thủ = hệ số × (giá đất + tiền đã xây) */
  takeoverRate: Number(process.env.CTP_TAKEOVER ?? 1.5),
  /** Phí xây Landmark = hệ số × phí xây một cấp */
  landmarkCostMult: 2,
  /** Thắng độc quyền: số cụm màu cần sở hữu trọn */
  monopolyGroups: 3,
  /** Lễ hội ở Sân Vận Động: tổ chức lại cùng thành phố thì hệ số tăng dần */
  festivalSteps: [3, 4, 6, 10, 20],
  /** Lễ hội từ thẻ Cơ Hội: bắt đầu thấp hơn */
  cardFestivalStart: 0,
};

/** Giá trị đã đầu tư vào một ô (đất + nhà/Landmark) */
export function investedValue(def: TileDef, level: number) {
  const b = def.buildCost ?? 0;
  const houses = Math.min(level, MAX_HOUSE_LEVEL) * b;
  const landmark = level > MAX_HOUSE_LEVEL ? b * RULES.landmarkCostMult : 0;
  return (def.price ?? 0) + houses + landmark;
}

/** Phí xây lên cấp `level` (từ cấp level-1) */
export function levelCost(def: TileDef, level: number) {
  return (def.buildCost ?? 0) * (level > MAX_HOUSE_LEVEL ? RULES.landmarkCostMult : 1);
}

export function groupTiles(group: string): TileDef[] {
  return BOARD.filter((t) => t.group === group);
}
