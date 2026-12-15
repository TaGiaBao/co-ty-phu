export type WeatherType = "NONE" | "MUA_NGAP_LUT" | "KET_XE";

export const WEATHER_NAMES: Record<WeatherType, string> = {
  NONE: "Trời đẹp",
  MUA_NGAP_LUT: "Mưa ngập lụt",
  KET_XE: "Kẹt xe giờ cao điểm",
};

/** Hệ số phụ phí Bến Xe / Ga / Sân Bay khi kẹt xe */
export const TRAFFIC_TRANSPORT_MULTIPLIER = 2;
