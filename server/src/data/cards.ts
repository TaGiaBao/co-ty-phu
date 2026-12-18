// Ô Cơ Hội rút từ một chồng thẻ trộn chung hai loại: Cơ Hội và Khí Tượng (trường deck).
// Mỗi thẻ Khí Tượng có một tác dụng riêng, không trùng nhau. Mỗi thẻ khai báo hiệu ứng (effect) — engine thực thi qua hook onCardExecute.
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
  | { type: "FESTIVAL" }
  /** Bão: mỗi người chơi bị tốc mái, giảm 1 cấp ở một căn nhà ngẫu nhiên (Landmark an toàn) */
  | { type: "STORM" }
  /** Mưa đá: mọi người chơi sửa mái theo số cấp nhà */
  | { type: "HAIL"; amount: number }
  /** Sét đánh người đang cầm nhiều tiền mặt nhất */
  | { type: "LIGHTNING"; rate: number }
  /** Trời quang: hết thời tiết đang diễn ra + thưởng tiền */
  | { type: "CLEAR_SKY"; amount: number };

export interface CardDef {
  id: string;
  deck: DeckType;
  title: string;
  memeText: string;
  /** Tác dụng của thẻ, in trên mặt thẻ */
  desc: string;
  /** Tên sprite thẻ phía client (03_Cards_And_UI) */
  art: string;
  effect: CardEffect;
}

const K = 1000;

export const CARDS: CardDef[] = [
  // ---------- CƠ HỘI ----------
  { id: "VIETLOTT", deck: "CO_HOI", title: "Trúng Vietlott", memeText: "Đổi đời sau một đêm!", desc: "Nhận 3 triệu", art: "card_vietlott", effect: { type: "MONEY", amount: 3000 * K } },
  { id: "BUN_CHA", deck: "CO_HOI", title: "Bún chả đầu ngõ", memeText: "Ăn no rồi đi tiếp thôi!", desc: "Được đi thêm 1 lượt", art: "card_bun_cha_v2", effect: { type: "EXTRA_TURN" } },
  { id: "GAP_CSGT", deck: "CO_HOI", title: "Gặp CSGT", memeText: "Anh ơi cho em xem giấy tờ xe...", desc: "Không có Mũ bảo hiểm hay Trà đá: vào tù", art: "card_csgt", effect: { type: "FINE", amount: 1000 * K, jailIfNoHelmet: true } },
  { id: "DO_XE", deck: "CO_HOI", title: "Độ xe bị xích", memeText: "Pô độ kêu to quá, mời lên phường!", desc: "Nộp phạt 1.5 triệu", art: "card_do_xe", effect: { type: "FINE", amount: 1500 * K } },
  { id: "GIAI_TOA", deck: "CO_HOI", title: "Giải tỏa đền bù", memeText: "Nhà bị giải tỏa, được đền bù gấp đôi!", desc: "Mất căn nhà cao nhất, nhận gấp đôi giá đất", art: "card_giai_toa", effect: { type: "COMPENSATION" } },
  { id: "HOP_CHO", deck: "CO_HOI", title: "Họp chợ vỉa hè", memeText: "Ai đi qua cũng phải mua mớ rau!", desc: "3 vòng: ai đi qua 1 ô đất của bạn trả 200k", art: "card_hop_cho", effect: { type: "MARKET" } },
  { id: "VE_QUE", deck: "CO_HOI", title: "Về quê ăn Tết", memeText: "Chạy thẳng về Xuất Phát nhận lương!", desc: "Về Xuất Phát, nhận lương", art: "card_back_co_hoi", effect: { type: "MOVE_TO", tile: 0 } },
  { id: "DI_HO_GUOM", deck: "CO_HOI", title: "Dạo Hồ Gươm", memeText: "Cuối tuần ra bờ hồ hóng gió.", desc: "Đi tới Hồ Gươm", art: "card_back_co_hoi", effect: { type: "MOVE_TO", tile: 34 } },
  { id: "TANG_MU", deck: "CO_HOI", title: "Được tặng đồ", memeText: "Hàng xóm cho một món đồ hay ho.", desc: "Nhận 1 vật phẩm ngẫu nhiên", art: "card_back_co_hoi", effect: { type: "GIVE_ITEM" } },
  { id: "SINH_NHAT", deck: "CO_HOI", title: "Sinh nhật", memeText: "Mỗi người lì xì 200k nhé!", desc: "Mỗi người chơi khác tặng bạn 200k", art: "card_back_co_hoi", effect: { type: "COLLECT_FROM_ALL", amount: 200 * K } },
  { id: "LUI_BA_BUOC", deck: "CO_HOI", title: "Quên ví ở nhà", memeText: "Quay lại 3 ô lấy ví.", desc: "Lùi 3 ô", art: "card_back_co_hoi", effect: { type: "MOVE_BY", steps: -3 } },
  { id: "LE_HOI", deck: "CO_HOI", title: "Tổ chức Lễ Hội", memeText: "Phố mình mở hội, khách thuê trả gấp đôi!", desc: "Mở lễ hội ở ô đất đắt nhất của bạn", art: "card_back_co_hoi", effect: { type: "FESTIVAL" } },
  { id: "THIEN_THAN", deck: "CO_HOI", title: "Thiên thần hộ mệnh", memeText: "Lần sau vào đất người khác khỏi trả tiền.", desc: "Nhận Thẻ Thiên thần: miễn 1 lần tiền thuê", art: "card_back_co_hoi", effect: { type: "GIVE_ITEM", item: "THIEN_THAN" } },
  { id: "DU_LICH", deck: "CO_HOI", title: "Vé máy bay giá rẻ", memeText: "Ra Sân Bay Quốc Tế, lượt sau bay đi đâu tùy thích!", desc: "Tới sân bay, lượt sau bay tới ô bất kỳ", art: "card_back_co_hoi", effect: { type: "MOVE_TO", tile: 30 } },
  { id: "SUA_NHA", deck: "CO_HOI", title: "Sửa nhà mùa mưa", memeText: "Dột khắp nơi! 300k mỗi cấp nhà.", desc: "Trả 300k cho mỗi cấp nhà của bạn", art: "card_back_co_hoi", effect: { type: "PAY_PER_LEVEL", amount: 300 * K } },
  { id: "KET_XE_CA_NHAN", deck: "CO_HOI", title: "Hỏng xe giữa đường", memeText: "Xịt lốp ngay ngã tư, dắt bộ thôi!", desc: "Mất 1 lượt", art: "card_back_co_hoi", effect: { type: "SKIP_TURNS", turns: 1 } },
  { id: "CHONG_THE_NAO", deck: "CO_HOI", title: "Khổng Tử Bất Lực", memeText: "Chống thế b nào được...", desc: "Mất 200k", art: "card_khong_tu", effect: { type: "MONEY", amount: -200 * K } },

  // ---------- KHÍ TƯỢNG (mỗi thẻ một tác dụng riêng) ----------
  { id: "MUA_NGAP", deck: "KHI_TUONG", title: "Mưa ngập lụt", memeText: "Nước ngập tới yên xe, đi chậm lại!", desc: "3 vòng: mọi người chỉ đi nửa số bước", art: "card_back_khi_tuong", effect: { type: "WEATHER", weather: "MUA_NGAP_LUT", rounds: 3 } },
  { id: "KET_XE", deck: "KHI_TUONG", title: "Kẹt xe giờ cao điểm", memeText: "Nhích từng centimet...", desc: "3 vòng: tung đôi không được đi tiếp", art: "card_ket_xe", effect: { type: "WEATHER", weather: "KET_XE", rounds: 3 } },
  { id: "NANG_NONG", deck: "KHI_TUONG", title: "Nắng nóng 40 độ", memeText: "Cả phố đổ xô ra biển!", desc: "3 vòng: tiền thuê bãi biển ×3", art: "card_back_khi_tuong", effect: { type: "WEATHER", weather: "NANG_NONG", rounds: 3 } },
  { id: "SUONG_MU", deck: "KHI_TUONG", title: "Sương mù dày đặc", memeText: "Không thấy đường mà ký giấy tờ!", desc: "2 vòng: không ai được mua lại đất của nhau", art: "card_back_khi_tuong", effect: { type: "WEATHER", weather: "SUONG_MU", rounds: 2 } },
  { id: "MUA_THUAN", deck: "KHI_TUONG", title: "Mưa thuận gió hòa", memeText: "Được mùa, cả làng ăn mừng!", desc: "3 vòng: lương qua Xuất Phát ×2", art: "card_back_khi_tuong", effect: { type: "WEATHER", weather: "MUA_THUAN", rounds: 3 } },
  { id: "TRIEU_CUONG", deck: "KHI_TUONG", title: "Triều cường", memeText: "Phố Sài Gòn thành sông!", desc: "2 vòng: hàng phố từ Nguyễn Huệ tới Bùi Viện miễn tiền thuê", art: "card_back_khi_tuong", effect: { type: "WEATHER", weather: "TRIEU_CUONG", rounds: 2 } },
  { id: "BAO_TO", deck: "KHI_TUONG", title: "Bão về", memeText: "Tôn bay như lá!", desc: "Mỗi người chơi bị tốc mái: 1 căn nhà giảm 1 cấp (trừ Landmark)", art: "card_back_khi_tuong", effect: { type: "STORM" } },
  { id: "MUA_DA", deck: "KHI_TUONG", title: "Mưa đá", memeText: "Cục đá to bằng quả trứng!", desc: "Mọi người chơi trả 100k cho mỗi cấp nhà", art: "card_back_khi_tuong", effect: { type: "HAIL", amount: 100 * K } },
  { id: "SAM_SET", deck: "KHI_TUONG", title: "Sấm sét", memeText: "Trời đánh tránh... người nghèo!", desc: "Người cầm nhiều tiền mặt nhất mất 10%", art: "card_back_khi_tuong", effect: { type: "LIGHTNING", rate: 0.1 } },
  { id: "GIO_MUA", deck: "KHI_TUONG", title: "Gió mùa đẩy lưng", memeText: "Gió thuận chiều, khỏi đạp!", desc: "Bạn đi thêm 2 ô", art: "card_back_khi_tuong", effect: { type: "MOVE_BY", steps: 2 } },
  { id: "TROI_DEP", deck: "KHI_TUONG", title: "Trời quang mây tạnh", memeText: "Nắng đẹp, bán hàng đắt như tôm tươi!", desc: "Hết mọi thời tiết xấu, bạn nhận 1 triệu", art: "card_back_khi_tuong", effect: { type: "CLEAR_SKY", amount: 1000 * K } },
];
