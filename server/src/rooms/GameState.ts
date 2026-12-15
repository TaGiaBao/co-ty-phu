// Colyseus Schema 5 — đồng bộ delta nhị phân cho SDK Web/Unity/Godot-GDExtension và công cụ giám sát.
// (Client Godot thuần GDScript trong dự án này đọc message "snapshot" thay vì giải mã Schema.)
// Mỗi class giữ dưới giới hạn 63 trường.
import { schema, t, type SchemaType } from "@colyseus/schema";

export const PlayerSchema = schema({
  name: t.string(),
  character: t.string(),
  money: t.number(),
  tileIndex: t.uint8(),
  inJail: t.boolean(),
  jailTurns: t.uint8(),
  isBankrupt: t.boolean(),
  isAutoPilot: t.boolean(),
  connected: t.boolean(),
  moodAnim: t.string(),
  /** Vật phẩm bí mật: chỉ StateView của chủ sở hữu nhận được */
  items: t.array("string").view(),
}, "Player");
export type PlayerSchema = SchemaType<typeof PlayerSchema>;

export const TileSchema = schema({
  owner: t.string(),
  level: t.uint8(),
  mortgaged: t.boolean(),
  hasBarrier: t.boolean(),
  marketRounds: t.uint8(),
}, "Tile");
export type TileSchema = SchemaType<typeof TileSchema>;

export const WeatherSchema = schema({
  type: t.string(),
  remainingRounds: t.uint8(),
}, "Weather");
export type WeatherSchema = SchemaType<typeof WeatherSchema>;

export const GameState = schema({
  phase: t.string(),
  currentTurn: t.string(),
  round: t.uint16(),
  turnDeadline: t.number(),
  weather: WeatherSchema,
  players: t.map(PlayerSchema),
  tiles: t.array(TileSchema),
}, "GameState");
export type GameState = SchemaType<typeof GameState>;
