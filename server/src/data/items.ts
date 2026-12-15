// Vật phẩm bổ trợ (giữ bí mật trên tay — chỉ chủ sở hữu thấy).
export type ItemId = "LO_COT" | "MU_BAO_HIEM" | "VE_XE_OM" | "TRA_DA" | "QUAT_NAN" | "CHIA_KHOA" | "THIEN_THAN";

export interface ItemDef {
  id: ItemId;
  name: string;
  desc: string;
  /** "active" = người chơi chủ động dùng; "passive" = tự kích hoạt khi bị phạt */
  usage: "active" | "passive";
}

export const ITEMS: Record<ItemId, ItemDef> = {
  LO_COT: { id: "LO_COT", name: "Lô cốt", desc: "Đặt rào chắn lên một ô trống. Ai đi qua sẽ bị ép dừng tại đó (rào bị gỡ).", usage: "active" },
  MU_BAO_HIEM: { id: "MU_BAO_HIEM", name: "Mũ bảo hiểm Grab", desc: "Tự động miễn một khoản phạt hoặc một lần bị CSGT bắt vào tù.", usage: "passive" },
  VE_XE_OM: { id: "VE_XE_OM", name: "Vé xe ôm", desc: "Thay vì tung xúc xắc, chọn đi thẳng tới một ô phía trước (tối đa 12 ô, không nhận lương qua Xuất Phát).", usage: "active" },
  TRA_DA: { id: "TRA_DA", name: "Trà đá vỉa hè", desc: "Tự động giảm 50% một khoản phạt.", usage: "passive" },
  QUAT_NAN: { id: "QUAT_NAN", name: "Quạt nan", desc: "Xua tan thời tiết xấu đang diễn ra trên toàn bàn cờ.", usage: "active" },
  CHIA_KHOA: { id: "CHIA_KHOA", name: "Ổ khóa & chìa khóa", desc: "Ra tù ngay lập tức, không mất tiền.", usage: "active" },
  THIEN_THAN: { id: "THIEN_THAN", name: "Thẻ Thiên thần", desc: "Tự động miễn một lần trả tiền thuê đất cho đối thủ.", usage: "passive" },
};

export const ITEM_IDS = Object.keys(ITEMS) as ItemId[];
