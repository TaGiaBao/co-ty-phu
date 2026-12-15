import { createServer } from "./app.ts";

const port = Number(process.env.PORT ?? 2567);
const server = createServer();
await server.listen(port);
console.log(`🎲 Cờ Tỷ Phú server đang chạy tại ws://localhost:${port}`);
