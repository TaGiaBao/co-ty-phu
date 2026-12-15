// Xuất dữ liệu bàn cờ ra JSON (dùng cho cảnh chụp thử bàn cờ của client)
import { writeFileSync } from "node:fs";
import { BOARD, RULES } from "../src/data/board.ts";
writeFileSync(process.argv[2], JSON.stringify({ tiles: BOARD, rules: RULES }));
console.log("ok", BOARD.length);
