# Cờ Tỷ Phú 2D Pixel Thuần Việt — MVP

Game cờ tỷ phú nhiều người chơi, **server-authoritative**, dựng theo bản thiết kế kỹ thuật
(Colyseus 0.18 + TypeScript ở server, Godot 4 ở client, bộ pixel art thuần Việt).

```
ctp/
├─ server/                 Node.js + Colyseus 0.18 (Schema 5)
│  ├─ src/data/            board.ts (40 ô, giá VND, luật), cards.ts, items.ts, weather.ts
│  ├─ src/game/            engine.ts (FSM turnPhase), hooks.ts (Hook Pipeline), bot.ts, rng.ts (CSPRNG)
│  ├─ src/rooms/           GameRoom.ts (message, đồng hồ lượt, bot/AFK, reconnect), GameState.ts (Schema + StateView)
│  └─ test/                engine.test.ts (luật chơi), room.test.ts (qua WebSocket thật)
├─ client/                 Dự án Godot 4 (GDScript)
│  ├─ assets/01..05_*      Sprite cắt từ 2 ảnh tổng hợp (+ manifest.json tọa độ gốc)
│  ├─ scenes/              Lobby.tscn, Main.tscn
│  ├─ scripts/net/         msgpack.gd + colyseus_client.gd (giao thức Colyseus 0.18 viết bằng GDScript)
│  └─ scripts/             game.gd (autoload), lobby.gd, main.gd, board.gd, dice_view.gd, weather_fx.gd
└─ tools/slice_assets.py   Cắt lại sprite từ ảnh gốc
```

## Chạy thử

1. **Server** (cần Node 22+):
   ```powershell
   cd D:\ctp\server; npm install; npm run dev
   ```
   Server lắng nghe `ws://localhost:2567` (đổi bằng biến `PORT`).
2. **Client**: mở `D:\ctp\client` bằng Godot 4.7 rồi bấm Play, hoặc:
   ```powershell
   D:\XODN\tools\godot\Godot_v4.7.2-stable_win64.exe --path D:\ctp\client
   ```
3. Ở Sảnh: nhập tên, chọn nhân vật → **ĐẤU NHANH**, hoặc **TẠO PHÒNG RIÊNG** rồi gửi mã mời cho bạn bè.
   Trong phòng chờ, chủ phòng bấm **+ BOT** và **BẮT ĐẦU** (tối thiểu 2 người).
   Mở nhiều cửa sổ Godot để chơi nhiều người trên một máy.

Kiểm thử:
```powershell
cd D:\ctp\server; npm test; npm run typecheck
```

## Luật đã cài (theo FSM trong báo cáo)

`WAITING → TURN_START → AWAIT_ROLL → RESOLVING → ACTION ↔ LIQUIDATE → GAME_OVER`

- Xúc xắc CSPRNG (`crypto.randomInt`), tung đôi được tung tiếp, 3 lần đôi vào tù; ra tù bằng tung đôi / nộp 500k / chìa khóa, sau 3 lượt tự nộp phạt.
- Qua Xuất Phát nhận 2tr. Mua đất, thuê theo cấp: đất trống (×2 nếu đủ cụm) → nhà cấp 4 → nhà ống → chung cư mini. Bãi biển, Thuế.
- Thiếu tiền → **LIQUIDATE**: nợ được ghi lại, chủ nợ chỉ nhận tiền khi trả xong (không sinh tiền ảo); bán nhà / thế chấp; hết tài sản thì phá sản, tài sản về chủ nợ.
- Thắng: còn 1 người, hoặc hết 40 vòng thì xếp theo tổng tài sản (`RULES.maxRounds`).
- **Hook pipeline** (`hooks.ts`): `onBeforeRoll`, `onStepMove`, `onCalculateFee`, `onBeforePayFine`, `onBeforeJail`, `onTurnStart`.
  - Thẻ: Gặp CSGT, Độ xe bị xích, Giải tỏa đền bù, Họp chợ vỉa hè, Vietlott, Bún chả (đi tiếp), Khổng Tử bất lực, Kẹt xe (mất lượt)… — 28 thẻ (17 Cơ Hội + 11 Khí Tượng) trộn chung, rút ở 4 ô Cơ Hội (2, 12, 22, 32 — mỗi góc bàn một ô).
  - Vật phẩm: Lô cốt (ép dừng), Vé xe ôm (chọn ô ≤12, không nhận lương qua GO), Mũ bảo hiểm (miễn phạt / thoát CSGT), Trà đá (giảm 50% phạt), Quạt nan (xua thời tiết), Chìa khóa (ra tù).
  - Thẻ Khí Tượng, mỗi thẻ một tác dụng: Mưa ngập lụt (đi nửa số bước, 3 vòng), Kẹt xe (tung đôi không được đi tiếp, 3 vòng), Nắng nóng (bãi biển ×3, 3 vòng), Sương mù (cấm mua lại đất, 2 vòng), Mưa thuận gió hòa (lương Xuất Phát ×2, 3 vòng), Triều cường (ô 1–9 miễn thuê, 2 vòng), Bão (mỗi người giảm 1 cấp một căn nhà), Mưa đá (mọi người trả 100k/cấp nhà), Sấm sét (người nhiều tiền mặt nhất mất 10%), Gió mùa (đi thêm 2 ô), Trời quang (xóa thời tiết, nhận 1tr).
- Bảo mật: mọi hành động kiểm tra `client.sessionId === currentTurn` và pha hiện tại; giới hạn 20 tin nhắn/giây; vật phẩm trên tay chỉ gửi cho chủ (Schema `.view()` + StateView, và `myItems` trong snapshot).
- Rớt mạng: server giữ chỗ 30 giây (`allowReconnection`); client tự thử lại theo hàm mũ (15 lần, 100ms → 5s, đệm 10 tin nhắn); token lưu ở `user://session.json` nên mở lại game vẫn “Vào lại ván”. Rời hẳn → `isAutoPilot`, Bot đánh thay. Hết giờ lượt (25/30/45 giây) → server tự xử lý.
- Hết ván: ghi audit log (chuỗi xúc xắc, nhật ký, thứ hạng) vào `server/data/matches/<roomId>.json`.

## Luật kiểu Cờ Tỷ Phú ZingPlay (cập nhật)

Luật chơi theo kiểu Cờ Tỷ Phú ZingPlay; đồ họa riêng của game giữ nguyên.

- **Mua đất xong xây luôn tới Lv2** trên ô đó. Từ **vòng bàn thứ 2** (đã qua Xuất Phát), quay lại đất mình thì lên **Lv3**. Không cần đủ cụm màu, nhưng chỉ xây được trên ô vừa dừng chân.
- **Landmark** (cấp 4): dừng lại ô đã có 3 nhà của mình thì được xây. Tiền thuê bằng 1.6 lần Chung cư mini. Landmark không bị mua lại.
- **Mua lại** (chỉ từ vòng bàn thứ 2): trả tiền thuê xong, được mua ô của đối thủ với giá gấp 2 lần (đất + nhà). Mua xong được xây tiếp.
- **Đủ cụm màu**: tiền thuê gấp đôi ở mọi cấp. **Lễ Hội** (thẻ Cơ Hội hoặc Khí Tượng): tiền thuê ô đắt nhất của mình gấp đôi.
- **Sân Bay Quốc Tế** (ô 20): lượt sau được bay tới bất kỳ ô nào, gửi message `travel {targetTile}`.
- **Dừng đúng Xuất Phát**: được xây miễn phí 1 cấp nhà trên một ô đất bất kỳ của mình.
- **Thuế** (một ô duy nhất, ô 38): 10% tổng tài sản, tối thiểu 500k.
- **Thắng độc quyền** ngay lập tức khi sở hữu một trong ba thứ: trọn 3 cụm màu, mọi ô mua được trên một hàng, hoặc cả 4 bãi biển.
- Vật phẩm mới **Thẻ Thiên thần**: tự miễn 1 lần trả tiền thuê.
- Snapshot có thêm `offer {kind: BUY|UPGRADE|TAKEOVER|FREE_UPGRADE, tile, cost, maxLevel}` và `winReason`. Action mới: `property_action TAKEOVER`.
- **Màu người chơi**: chọn ở sảnh hoặc trong phòng chờ (`set_color`, `set_character`). Màu không được trùng, nhân vật thì được. Nhà trên bàn cờ vẽ theo màu chủ đất, mỗi cấp một kiểu kiến trúc (nhà cấp 4, nhà ống, chung cư, tháp Landmark), không ghi chữ LV; ảnh nhà được tạo bằng `python tools/draw_houses.py` vào `client/assets/02_Dice_And_Board/owned/`.
- Mô phỏng 200 ván 4 bot: khoảng 30% thắng độc quyền, 40% còn một người, 25% hết vòng. Trung bình 30 vòng.

## Nâng cấp đồ họa (giữ phong cách bàn cờ hiện tại)

- **Hiệu ứng** (`client/scripts/fx.gd`): nhà mọc lên kèm bụi và lấp lánh, pháo hoa khi xây Landmark, tiền bay từ người trả sang người nhận, pháo giấy và pháo hoa khi kết thúc ván.
- **Quân cờ**: thở nhẹ khi đứng yên, bụi khi đáp xuống, vòng sáng nhấp nháy dưới chân người đang tới lượt. Khi tung xúc xắc, quân đứng yên chỗ cũ và một con trỏ màu chỉ ô sẽ tới, rồi quân mới đi từng bước.
- **Xúc xắc**: bo góc, có độ dày, tung lên rồi nảy xuống.
- **Giao diện**: nút kiểu khối nổi (lún khi bấm), chữ đậm, khung người đang tới lượt phát sáng theo màu người chơi.
- **Bàn cờ**: bóng mây trôi, nắng ấm góc trên, viền tối nhẹ quanh màn hình.
- **Tiền**: hiển thị gọn (15 tr, 1.45 tr, 600k). Đã sửa lỗi 10 tr bị hiện thành "1 tr".

## Đồ họa nâng cao (bản "pro")

- **Camera điện ảnh**: phóng to 1.32 lần bám theo quân đang đi, xong thì lùi về toàn cảnh. Rung màn hình khi vào tù, phá sản, bị mua lại, trả tiền thuê lớn.
- **Quân cờ**: nhảy vòng cung có nén/giãn (lấy đà → bay → chạm đất), bóng co lại khi bay, nhảy nhanh dần khi đi đường dài.
- **Xúc xắc lớn** bay từ góc người chơi ra bàn, xoay, nảy, rồi hiện tổng ("8", "ĐÔI!").
- **Banner sự kiện** có tia sáng xoay và vệt sáng quét: LANDMARK!, MUA LẠI!, VÀO TÙ!, PHÁ SẢN!, DU LỊCH, LỄ HỘI!
- **Giao diện kiểu kính bóng** (`shaders/glass.gdshader`): gradient, vệt bóng, vệt sáng quét. Nền mờ phía sau hộp thoại (`shaders/backdrop_blur.gdshader`), hộp thoại bật lên có độ nảy, ruy băng tiêu đề.
- **Thẻ người chơi**: ảnh đại diện tròn viền màu, số tiền chạy dần, nhãn "ĐANG ĐI" nhún nhảy, viền phát sáng.
- **Phông chữ**: Segoe UI có sẵn trên Windows, đủ dấu tiếng Việt. Trên máy khác sẽ tự dùng phông dự phòng.

## Bàn cờ dễ đọc (tách lớp rõ)

- Mỗi ô là một tấm nổi, các ô tách nhau bằng rãnh xanh đậm, mép dưới có độ dày, mép trên có vệt sáng. Ô đất nền kem, ô đặc biệt nền xanh bạc hà.
- Có bóng đổ từ vành ô xuống khu trung tâm và một đường viền đậm ở mép trong. Khu trung tâm hơi dịu màu để vành ô nổi lên.
- **Biển tên** trắng bo góc, viền theo màu cụm. Khi có chủ, biển tô nhạt theo màu chủ đất, viền dày màu chủ.
- Ở cạnh gần người xem, chữ nằm phía ngoài, còn nhà và quân đứng phía trong; cạnh xa thì ngược lại, nên không che nhau. Hình minh họa của ô được thu nhỏ và đẩy sang phía đối diện biển tên.

## Làm rõ hình ảnh

- Bật mipmap cho ảnh bàn cờ, nhà, nhân vật và môi trường. Bàn cờ được thu nhỏ bằng `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` nên không còn răng cưa.
- Khu thành phố và mặt nước giữa bàn dùng `shaders/vivid.gdshader`: tăng nét, tương phản và độ bão hòa.
- Tiêu đề "CƠ HỘI!" / "KHÍ TƯỢNG!" vẽ bằng chữ thật trên ruy băng; không dùng ảnh `banner_*.png` bị cắt nét nữa.
- Mặt sau thẻ vẽ bằng code. Thẻ không có tranh riêng thì hiện biểu tượng lớn (`CARD_ICONS` trong `main.gd`).
- Ảnh thẻ bị dải đen ở mép được cắt bằng `python tools/trim_cards.py <tên ảnh>`. Bản gốc lưu ở `archive/cards_orig/`.

## Bản đồ mới (sân vận động, sân bay, bãi biển)

- **Ô 7, 17, 24, 33** (mỗi dãy một bãi) đổi từ Khí Tượng thành **bãi biển**: Biển Vũng Tàu, Biển Mỹ Khê, Biển Phú Quốc. Giá 2tr, không xây nhà, thuê 300k / 600k / 1.2tr theo số bãi biển cùng chủ. Dừng lần đầu: mua và cắm **cờ** màu người chơi; lần sau dừng lại (1tr) cắm **ô dù**, thuê ×2. Thẻ thời tiết gộp vào bộ Cơ Hội.
- **Ô 30** bỏ "Vào tù / Gặp CSGT", đổi thành **Sân Bay Quốc Tế**: lượt sau bay tới ô bất kỳ. Vẫn vào tù được khi tung đôi 3 lần hoặc rút thẻ.
- **Ô 20** đổi thành **Sân Vận Động Trống Đồng**, vẽ bằng code trong `client/scripts/stadium.gd`. Dừng ở đây được chọn một thành phố của mình tổ chức lễ hội: tiền thuê ×3. Tổ chức lại cùng thành phố thì tăng ×4 → ×6 → ×10 → ×20. Đổi sang thành phố khác thì làm lại từ ×3. Message: `property_action {action: "FESTIVAL", tileId}`.
- **Giá thành phố tăng dần** theo chiều kim đồng hồ, từ 600k (Nguyễn Huệ) tới 4tr (Landmark 81). Tiền thuê và phí xây tính theo thứ hạng (`src/data/board.ts`).
- **Chọn loại nhà**: hộp thoại mua đất cho chọn "Chỉ đất / Nhà cấp 4 / Nhà ống / Chung cư mini" kèm tổng tiền (`BUY {level}`). Hộp thoại xây cho chọn thẳng cấp muốn lên (`UPGRADE {tileId, targetLevel}`).

## Cân bằng gameplay (đo bằng mô phỏng)

Chạy `npx tsx tools/balance_sim.ts 600` trong `server/` để mô phỏng 600 ván 4 bot. Có thể thử thông số qua biến môi trường `CTP_RENT_SCALE`, `CTP_SALARY`, `CTP_TAKEOVER`, `CTP_SEAT`.

| Chỉ số | Trước | Sau |
|---|---|---|
| Tỉ lệ thắng theo thứ tự lượt đi | 30.5 / 27.3 / 25.5 / 16.8% | 26.0 / 24.7 / 25.2 / 24.2% |
| Số vòng (trung vị, p90) | 28, 41 | 20, 31 |
| Thắng độc quyền | 24% | 34% |
| Hết vòng (thắng theo tài sản) | 18.5% | 19.5% |

Thông số đã chỉnh:
- Thuê ×1.3.
- Lương qua Xuất Phát 1.5tr.
- Mua lại ×1.5.
- Người đi sau được bù 900k cho mỗi lượt đứng sau.
- Giới hạn 30 vòng.
- Thêm kiểu thắng **độc quyền du lịch biển** (cả 4 bãi biển).

Bot giữ khoản dự phòng theo mức thuê nguy hiểm nhất trong 12 ô phía trước, ưu tiên mua hoặc mua lại ô giúp gom cụm và ô chặn đối thủ sắp gom đủ cụm. Khi được bay, bot chọn ô giúp gom cụm.

## Giao diện thông tin

- Ô có chủ hiện **mức thuê hiện tại** trên biển tên, màu theo chủ. Giá trị do server tính sẵn (`tiles[i].rent`).
- **Thẻ thông tin ô** đi theo chuột: chủ, loại nhà, mức thuê, lễ hội, giá mua lại, ai đang đứng ở ô.
- **Dòng tin sự kiện** ở cột trái hiện 3 tin mới nhất; tự mờ khi camera bám quân.
- **Bong bóng cảm xúc** trên đầu quân (😄 😭 😱) theo tâm trạng. Hiện "+1.5 tr" khi quân đi qua Xuất Phát.

## Khác biệt so với bản thiết kế (cố ý, cho MVP)

| Thiết kế | MVP hiện tại | Ghi chú |
|---|---|---|
| Client giải mã Schema delta qua SDK Godot (GDExtension, beta) | Client GDScript thuần đọc message `snapshot` (msgpack) | Không phụ thuộc plugin beta. Server **vẫn** đồng bộ Schema + StateView cho SDK Web/Unity sau này. |
| Redis Presence/Driver, ghép trận ELO (ZSET) | 1 tiến trình, ghép theo mã phòng (`filterBy(["code"])`) | Giai đoạn 2 |
| PostgreSQL + Drizzle, sổ cái kép | File JSON audit log | Giai đoạn 2: thay `persistMatch()` trong `GameRoom.ts` |
| JWT ở `beforeUpgrade`, `@colyseus/monitor` + basicAuth | Chưa có tài khoản | Giai đoạn 2 |
| Font pixel tiếng Việt (SVN-Determination, Pixelify Sans…) | Font mặc định của Godot (hiển thị dấu đúng) | Thêm font vào `client/assets/fonts` và gán Theme khi đã kiểm tra giấy phép |
| PM2 / NGINX / Cloudflare tách đôi tên miền | Chưa cấu hình | Phần hạ tầng |

## Giao thức (Server ↔ Client)

Client → Server: `roll_dice {useItem?, targetTile?}`, `property_action {action: BUY|SKIP_BUY|UPGRADE|SELL_HOUSE|MORTGAGE|UNMORTGAGE, tileId}`,
`use_item {itemId, targetTile?}`, `pay_bail`, `end_turn`, `declare_bankrupt`, `add_bot`, `remove_bot`, `start_game`, `chat {text}`, `sync`.

Server → Client: `board` (định nghĩa ô/vật phẩm), `snapshot` (trạng thái + `myItems` riêng), `dice_result`, `card_drawn`, `move`, `toast`, `action_result`, `game_over`, `chat`.

## Asset

`python tools/slice_assets.py "D:/Download/ảnh chi tiết tổng hợp"` cắt lại 66 sprite vào `client/assets/` (xóa nền tối, giữ viền đen).
Ảnh gốc chưa có xúc xắc đủ 6 mặt nên xúc xắc được vẽ bằng code (`dice_view.gd`); các ô chưa có hình địa danh dùng ô màu theo cụm + nhãn tên.
Các nút bấm vẽ bằng code (ảnh nút gốc có chữ “MUR ĐẤT” bị sai chính tả), file `btn_*.png` vẫn được cắt sẵn nếu cần.

## Giao diện trong ván (bản hiện tại)

- Nền trời sáng, bàn cờ phóng to (×1.22) đặt trên nền cỏ hình thoi, trang trí phố phường 4 góc.
- 4 góc màn hình: 4 người chơi (chân dung, tiền, số ô, vật phẩm, trạng thái, thanh đếm giờ của người đang đi).
- Giữa bàn cờ: lượt của ai, xúc xắc, nút lớn theo pha (ĐỔ XÚC XẮC / XÂY NHÀ / KẾT THÚC LƯỢT), túi đồ bí mật.
- Hộp thoại tự bật: Phòng chờ 4 chỗ, Mua đất (thẻ đất + bảng tiền thuê), Ngồi tù (tung đôi / nộp phạt / chìa khóa), Thiếu tiền (bán nhà, thế chấp, phá sản).
- Hộp thoại mở bằng nút dưới cùng: Tài sản của tôi (xây / bán / thế chấp / chuộc), Nhật ký, Luật chơi, Menu (Esc).
- Thẻ Cơ Hội / Khí Tượng: hiện mặt sau rồi lật sang mặt trước, kèm chữ hiệu ứng.
- Kiểm thử giao diện: `Godot --path client -- --autotest=<thư mục ảnh>` tự vào phòng, thêm bot, chơi và chụp màn hình.

## Bộ `VN_Monopoly_80_Assets_TachRoi`

`python tools/import_vn80.py archive/vn80_source` chỉ nhập 10 file cắt đúng: nhà 3 cấp, mặt sau 2 bộ thẻ, tranh thẻ Khổng Tử / Vietlott / Bún chả, chữ CƠ HỘI! và KHÍ TƯỢNG!.
Các file còn lại bị cắt lỗi (dính mảnh hình bên cạnh, sai nội dung so với tên file) nên chưa dùng.

## Bàn cờ v2 (theo bộ ảnh tham chiếu 5 lớp)

- Ảnh gốc lưu ở `archive/board_v2_source/layer_1..5.png` (2000×1125, các lớp khớp từng điểm ảnh).
- `python tools/extract_board_v2.py archive/board_v2_source` → `client/assets/06_Board_V2/`:
  lớp trung tâm (đường vòng, Chợ Bến Thành, Tháp Rùa, Lăng Bác, Cầu Rồng, nhà ga, xe cộ), 4 công trình góc,
  biểu tượng ô, logo, 2 bộ thẻ, xúc xắc, tiền + `manifest.json` (vị trí theo tọa độ ảnh).
- Mặt bàn, 40 ô, dải màu cụm, tên ô + giá vẽ bằng code trong `client/scripts/board.gd` theo đúng hình học ảnh
  (`tools/board_v2_geom.py`: 13 đơn vị/cạnh, ô góc 1,72, 9 ô thường). Nhãn chữ AI trong ảnh bị sai nên không dùng.
- 40 ô theo tài liệu thiết kế v2 (`server/src/data/board.ts`): 8 cụm Hồng / Cam / Nâu / Tím / Xanh lá / Xanh dương / Đỏ / Vàng,
  (đã đổi: Cơ Hội 2-12-22-32, Thuế 38, bãi biển 7-17-33) góc 20 Sân Bay Quốc Tế.

## Giao diện "Trà đá vỉa hè"

- **Sảnh**: mặt phố tường vôi vàng, cửa cuốn, mái bạt sọc, biển "TRÀ ĐÁ • NƯỚC CHÈ" và "SỬA XE • BƠM VÁ", cột điện dây rối, ghế nhựa, xe bánh mì, xe Cub, lá bàng rơi.
- **Bàn cờ** đặt trên vỉa hè gạch đỏ (có viên vá xi măng, vết nứt, lá rụng, vỏ hướng dương), xung quanh bày ghế đẩu, cốc trà đá, xe máy; bóng nắng xuyên tán bàng trôi chậm ở mép màn hình; dây điện vắt ngang phía trên.
- **Khung giao diện** kiểu bảng tôn kẻ tay: phông Bahnschrift đậm hẹp (đủ dấu tiếng Việt), viền dày, bóng đổ cứng, đinh vít 4 góc; nút bấm màu ghế nhựa (đỏ, xanh, xanh lá, nâu nước chè).
- **Dòng tin** thành "Bảng tin quán" viết phấn màu; dải trên cùng là biển hiệu đỏ treo dây điện.
- **Phòng chờ**: mỗi người chơi có một ghế đẩu theo màu của mình; chỗ trống hiện "Ghế trống".
- Mã: `client/scripts/street.gd` (dây điện, lá rơi, ghế nhựa, cảnh phố), `client/shaders/leaf_shade.gdshader` (bóng tán cây).

## Deploy (Render + GitHub)

- Bản web của game được Godot xuất vào `server/public/` (preset "Web" trong `client/export_presets.cfg`, bản không dùng luồng nên chạy được trên mọi hosting). Server Colyseus phục vụ luôn các file này, nên chỉ cần **một** dịch vụ web.
- Xuất lại bản web sau khi sửa client:
  `Godot --headless --path client --export-release "Web" ../server/public/index.html`
- `render.yaml` là Blueprint cho Render: thư mục gốc `server`, `npm ci --include=dev`, `npm start`, kiểm tra sức khỏe `/health`. Trên render.com chọn **New → Blueprint**, trỏ tới repo này; mỗi lần push nhánh `main` Render tự deploy lại.
- Bản web tự lấy địa chỉ máy chủ từ chính trang đang mở (`window.location.origin`); bản chạy trên máy vẫn nhập địa chỉ ở ô "Máy chủ".
- Gói miễn phí của Render ngủ sau ~15 phút không ai vào, lần mở đầu tiên sau đó mất khoảng 30–60 giây để thức dậy.

## Âm thanh

- Toàn bộ tiếng động và nhạc nền được tổng hợp bằng code: `python tools/make_sounds.py` → `client/assets/09_Audio/*.ogg` (tự soạn, không dùng mẫu có sẵn).
- `client/scripts/sound.gd` (autoload `Sound`): `Sound.play("dice")`, `Sound.rain(true)`; nút bật/tắt **TIẾNG** và **NHẠC** ở góc sảnh và trong MENU, lựa chọn được nhớ. Trên web, nhạc bắt đầu sau lần bấm đầu tiên.
- Thêm biểu tượng mới trong giao diện thì chạy lại `python tools/build_fonts.py` (phông đóng gói chỉ chứa biểu tượng đang dùng).

## Nhịp độ lượt chơi

- Server ước lượng thời gian client diễn xúc xắc, quân đi, lật thẻ (`animationMs` trong `GameRoom.ts`). Bot chỉ bấm bước tiếp theo khi các hoạt cảnh đã xong, cộng thêm thời gian "nghĩ" (`ROOM_CONFIG.botDelay`). Đồng hồ của người chơi cũng chỉ chạy từ lúc đó.
