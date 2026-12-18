export type WeatherType = "NONE" | "MUA_NGAP_LUT" | "KET_XE" | "NANG_NONG" | "SUONG_MU" | "MUA_THUAN" | "TRIEU_CUONG";

export const WEATHER_NAMES: Record<WeatherType, string> = {
  NONE: "Trời đẹp",
  MUA_NGAP_LUT: "Mưa ngập lụt",
  KET_XE: "Kẹt xe giờ cao điểm",
  NANG_NONG: "Nắng nóng 40 độ",
  SUONG_MU: "Sương mù dày đặc",
  MUA_THUAN: "Mưa thuận gió hòa",
  TRIEU_CUONG: "Triều cường",
};

/** Hệ số phụ phí Bến Xe / Ga khi kẹt xe */
export const TRAFFIC_TRANSPORT_MULTIPLIER = 2;
/** Nắng nóng: dân đổ ra biển, tiền thuê bãi biển nhân lên */
export const HEAT_BEACH_MULTIPLIER = 3;
/** Mưa thuận gió hòa: lương qua Xuất Phát nhân lên */
export const HARVEST_SALARY_MULTIPLIER = 2;
/** Triều cường: hàng phố Sài Gòn (ô 1–9) ngập, khách khỏi trả tiền thuê */
export const FLOODED_TILES = [1, 9] as const;
