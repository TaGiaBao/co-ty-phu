// Bộ thẻ Cơ Hội (thẻ thời tiết cũ của Khí Tượng đã gộp vào, vì bàn cờ không còn ô Khí Tượng).
// Hai bộ thẻ: Cơ Hội & Khí Tượng. Mỗi thẻ khai báo hiệu ứng (effect) — engine thực thi qua hook onCardExecute.
import type { ItemId } from "./items.ts";
import type { WeatherType } from "./weather.ts";

export type DeckType = "CO_HOI" | "KHI_TUONG";

export type CardEffect =
  | { type: "MONEY"; amount: number }
  /** Tiền phạt: Mũ bảo hiểm miễn, Trà đá giảm 50% (hook onBeforePayFine) */
  | { type: "FINE"; amount: number; jailIfNoHelmet?: boolean }
  | { type: "GO_TO_JAIL" }
  | { type: "MOVE_TO"; tile: number }
  | { type: "MOVE_BY"; steps: number }
  | { type: "EXTRA_TURN" }
  | { type: "SKIP_TURNS"; turns: number }
  | { type: "GIVE_ITEM"; item?: ItemId }
  | { type: "WEATHER"; weather: WeatherType; rounds: number }
  | { type: "COMPENSATION" }
  | { type: "MARKET" }
  | { type: "COLLECT_FROM_ALL"; amount: number }
  | { type: "PAY_PER_LEVEL"; amount: number }
  /** Tổ chức Lễ Hội trên ô đắt nhất của mình: tiền thuê ×2 */
  | { type: "FESTIVAL" };

export interface CardDef {
  id: string;
  deck: DeckType;
  title: string;
  memeText: string;
  /** Tên sprite thẻ phía client (03_Cards_And_UI) */
  art: string;
  effect: CardEffect;
}

const K = 1000;

export const CARDS: CardDef[] = [
  // ---------- CƠ HỘI ----------
  { id: "VIETLOTT", deck: "CO_HOI", title: "Trúng Vietlott", memeText: "Đổi đời sau một đêm!", art: "card_vietlott", effect: { type: "MONEY", amount: 3000 * K } },
  { id: "BUN_CHA", deck: "CO_HOI", title: "Bún chả đầu ngõ", memeText: "Ăn no rồi đi tiếp thôi!", art: "card_bun_cha_v2", effect: { type: "EXTRA_TURN" } },
  { id: "GAP_CSGT", deck: "CO_HOI", title: "Gặp CSGT", memeText: "Anh ơi cho em xem giấy tờ xe...", art: "card_csgt", effect: { type: "FINE", amount: 1000 * K, jailIfNoHelmet: true } },
  { id: "DO_XE", deck: "CO_HOI", title: "Độ xe bị xích", memeText: "Pô độ kêu to quá, mời lên phường!", art: "card_do_xe", effect: { type: "FINE", amount: 1500 * K } },
  { id: "GIAI_TOA", deck: "CO_HOI", title: "Giải tỏa đền bù", memeText: "Nhà bị giải tỏa, được đền bù gấp đôi!", art: "card_giai_toa", effect: { type: "COMPENSATION" } },
  { id: "HOP_CHO", deck: "CO_HOI", title: "Họp chợ vỉa hè", memeText: "Ai đi qua cũng phải mua mớ rau!", art: "card_hop_cho", effect: { type: "MARKET" } },
  { id: "VE_QUE", deck: "CO_HOI", title: "Về quê ăn Tết", memeText: "Chạy thẳng về Xuất Phát nhận lương!", art: "card_back_co_hoi", effect: { type: "MOVE_TO", tile: 0 } },
  { id: "DI_HO_GUOM", deck: "CO_HOI", title: "Dạo Hồ Gươm", memeText: "Cuối tuần ra bờ hồ hóng gió.", art: "card_back_co_hoi", effect: { type: "MOVE_TO", tile: 34 } },
  { id: "TANG_MU", deck: "CO_HOI", title: "Được tặng đồ", memeText: "Hàng xóm cho một món đồ hay ho.", art: "card_back_co_hoi", effect: { type: "GIVE_ITEM" } },
  { id: "SINH_NHAT", deck: "CO_HOI", title: "Sinh nhật", memeText: "Mỗi người lì xì 200k nhé!", art: "card_back_co_hoi", effect: { type: "COLLECT_FROM_ALL", amount: 200 * K } },
  { id: "LUI_BA_BUOC", deck: "CO_HOI", title: "Quên ví ở nhà", memeText: "Quay lại 3 ô lấy ví.", art: "card_back_co_hoi", effect: { type: "MOVE_BY", steps: -3 } },
  { id: "LE_HOI", deck: "CO_HOI", title: "Tổ chức Lễ Hội", memeText: "Phố mình mở hội, khách thuê trả gấp đôi!", art: "card_back_co_hoi", effect: { type: "FESTIVAL" } },
  { id: "THIEN_THAN", deck: "CO_HOI", title: "Thiên thần hộ mệnh", memeText: "Lần sau vào đất người khác khỏi trả tiền.", art: "card_back_co_hoi", effect: { type: "GIVE_ITEM", item: "THIEN_THAN" } },
  { id: "DU_LICH", deck: "CO_HOI", title: "Vé máy bay giá rẻ", memeText: "Ra Sân Bay Quốc Tế, lượt sau bay đi đâu tùy thích!", art: "card_back_co_hoi", effect: { type: "MOVE_TO", tile: 20 } },
  { id: "SUA_NHA", deck: "CO_HOI", title: "Sửa nhà mùa mưa", memeText: "Dột khắp nơi! 300k mỗi cấp nhà.", art: "card_back_co_hoi", effect: { type: "PAY_PER_LEVEL", amount: 300 * K } },

  // ---------- KHÍ TƯỢNG ----------
  { id: "MUA_NGAP", deck: "CO_HOI", title: "Mưa ngập lụt", memeText: "Nước ngập tới yên xe, đi chậm lại!", art: "card_back_khi_tuong", effect: { type: "WEATHER", weather: "MUA_NGAP_LUT", rounds: 3 } },
  { id: "KET_XE", deck: "CO_HOI", title: "Kẹt xe giờ cao điểm", memeText: "Bến xe, sân bay tăng phụ phí!", art: "card_ket_xe", effect: { type: "WEATHER", weather: "KET_XE", rounds: 3 } },
  { id: "KET_XE_CA_NHAN", deck: "CO_HOI", title: "Kẹt xe", memeText: "Kẹt cứng ngã tư, mất 1 lượt.", art: "card_ket_xe", effect: { type: "SKIP_TURNS", turns: 1 } },
  { id: "CHONG_THE_NAO", deck: "CO_HOI", title: "Khổng Tử Bất Lực", memeText: "Chống thế b nào được...", art: "card_khong_tu", effect: { type: "MONEY", amount: -200 * K } },
  { id: "TROI_DEP", deck: "CO_HOI", title: "Trời quang mây tạnh", memeText: "Nắng đẹp, bán hàng đắt như tôm tươi!", art: "card_back_khi_tuong", effect: { type: "MONEY", amount: 1000 * K } },
  { id: "BAO_TO", deck: "CO_HOI", title: "Bão về", memeText: "Gia cố nhà cửa: 200k mỗi cấp nhà.", art: "card_back_khi_tuong", effect: { type: "PAY_PER_LEVEL", amount: 200 * K } },
  { id: "NANG_NONG", deck: "CO_HOI", title: "Nắng nóng 40 độ", memeText: "Mua quạt nan chống nóng.", art: "card_back_khi_tuong", effect: { type: "GIVE_ITEM", item: "QUAT_NAN" } },
  { id: "GIO_MUA", deck: "CO_HOI", title: "Gió mùa đẩy lưng", memeText: "Gió thuận chiều, đi thêm 2 ô.", art: "card_back_khi_tuong", effect: { type: "MOVE_BY", steps: 2 } },
  { id: "MUA_THUAN", deck: "CO_HOI", title: "Mưa thuận gió hòa", memeText: "Được mùa, mở hội làng!", art: "card_back_khi_tuong", effect: { type: "FESTIVAL" } },
  { id: "CHO_TRUA", deck: "CO_HOI", title: "Trưa hè uống trà đá", memeText: "Nhận 1 cốc trà đá vỉa hè.", art: "card_back_khi_tuong", effect: { type: "GIVE_ITEM", item: "TRA_DA" } },
  { id: "TRIEU_CUONG", deck: "CO_HOI", title: "Triều cường", memeText: "Đường thành sông, ra Nhà Tù tránh nước?!", art: "card_back_khi_tuong", effect: { type: "GO_TO_JAIL" } },
];
