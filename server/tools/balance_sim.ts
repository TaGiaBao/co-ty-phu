// Mô phỏng nhiều ván 4 bot để đo cân bằng: kiểu thắng, số vòng, lợi thế lượt đi, mức lễ hội cao nhất.
// Chạy: npx tsx tools/balance_sim.ts [số ván]
import { GameEngine } from "../src/game/engine.ts";
import { botStep } from "../src/game/bot.ts";
import { cryptoRng } from "../src/game/rng.ts";
import { BOARD } from "../src/data/board.ts";

const N = Number(process.argv[2] ?? 400);
const reasons: Record<string, number> = {};
const seatWins = [0, 0, 0, 0];
const rounds: number[] = [];
let maxFest = 0;
const festHist: Record<number, number> = {};
let firstBankruptRound = 0;
let bankruptGames = 0;
const landLanding: Record<string, number> = {};

for (let g = 0; g < N; g++) {
  const e = new GameEngine({ rng: cryptoRng });
  for (let i = 0; i < 4; i++) e.addPlayer("p" + i, "P" + i, "ANH_NAM", true);
  e.start();
  let steps = 0;
  let firstBk = 0;
  while (e.phase !== "GAME_OVER" && steps++ < 50000) {
    botStep(e);
    for (const t of e.tiles) if (t.festival > maxFest) maxFest = t.festival;
    if (!firstBk && e.players.some((p) => p.isBankrupt)) firstBk = e.round;
  }
  for (const t of e.tiles) if (t.festival) festHist[t.festival] = (festHist[t.festival] ?? 0) + 1;
  if (firstBk) {
    firstBankruptRound += firstBk;
    bankruptGames++;
  }
  reasons[e.winReason ?? "STUCK"] = (reasons[e.winReason ?? "STUCK"] ?? 0) + 1;
  const w = e.players.findIndex((p) => p.id === e.winnerId);
  if (w >= 0) seatWins[w]++;
  rounds.push(e.round);
  for (const t of e.tiles.map((t, i) => ({ t, i }))) if (t.t.owner) landLanding[BOARD[t.i].kind] = (landLanding[BOARD[t.i].kind] ?? 0) + 1;
}
rounds.sort((a, b) => a - b);
const pct = (x: number) => `${((x / N) * 100).toFixed(1)}%`;
console.log("Kiểu thắng:", Object.fromEntries(Object.entries(reasons).map(([k, v]) => [k, pct(v)])));
console.log("Thắng theo thứ tự đi:", seatWins.map(pct).join(" / "));
console.log(`Số vòng: trung vị ${rounds[N >> 1]}, p10 ${rounds[Math.floor(N * 0.1)]}, p90 ${rounds[Math.floor(N * 0.9)]}`);
console.log(`Vòng có người phá sản đầu tiên (tb): ${(firstBankruptRound / Math.max(1, bankruptGames)).toFixed(1)}`);
console.log("Lễ hội cuối ván (hệ số: số lần):", festHist, "cao nhất", maxFest);
