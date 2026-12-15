"""Hình học bàn cờ trong ảnh tham chiếu (2000x1125): đỉnh mặt bàn T/R/B/L, 13 đơn vị mỗi cạnh,
ô góc C đơn vị, 9 ô thường mỗi cạnh. Dùng chung cho tách ảnh và (sao chép số) cho Godot."""
T = (998.0, 70.0); R = (1968.0, 568.0); B = (998.0, 1074.0); L = (32.0, 568.0)
N = 13.0
C = 1.72
W = (N - 2 * C) / 9.0


def P(s, t):
    """Điểm trên mặt bàn: s theo hướng T->R, t theo hướng T->L."""
    x = T[0] + (R[0] - T[0]) * s / N + (L[0] - T[0]) * t / N
    y = T[1] + (R[1] - T[1]) * s / N + (L[1] - T[1]) * t / N
    return (x, y)


def tile_rect(i):
    """(s0, s1, t0, t1) của ô i. 0 = Xuất phát (đáy), 10 = Nhà tù (trái), 20 = Sân bay (đỉnh), 30 = CSGT (phải)."""
    if i == 0: return (N - C, N, N - C, N)
    if i < 10: return (N - C - i * W, N - C - (i - 1) * W, N - C, N)
    if i == 10: return (0, C, N - C, N)
    if i < 20: k = i - 10; return (0, C, N - C - k * W, N - C - (k - 1) * W)
    if i == 20: return (0, C, 0, C)
    if i < 30: k = i - 20; return (C + (k - 1) * W, C + k * W, 0, C)
    if i == 30: return (N - C, N, 0, C)
    k = i - 30; return (N - C, N, C + (k - 1) * W, C + k * W)


def tile_poly(i):
    s0, s1, t0, t1 = tile_rect(i)
    return [P(s0, t0), P(s1, t0), P(s1, t1), P(s0, t1)]


def tile_center(i):
    s0, s1, t0, t1 = tile_rect(i)
    return P((s0 + s1) / 2, (t0 + t1) / 2)
