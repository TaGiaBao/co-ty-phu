import { randomInt } from "node:crypto";
import type { Rng } from "./types.ts";

/** CSPRNG — dùng cho mọi lượt tung xúc xắc và xáo bài */
export const cryptoRng: Rng = {
  int: (min, max) => randomInt(min, max),
};

/** RNG cố định cho test: trả lần lượt các giá trị đã cho (quay vòng) */
export function scriptedRng(values: number[]): Rng {
  let i = 0;
  return {
    int(min, max) {
      const v = values[i++ % values.length];
      if (v < min || v >= max) throw new Error(`scriptedRng: ${v} ngoài [${min},${max})`);
      return v;
    },
  };
}

export function shuffle<T>(arr: T[], rng: Rng): T[] {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = rng.int(0, i + 1);
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}
