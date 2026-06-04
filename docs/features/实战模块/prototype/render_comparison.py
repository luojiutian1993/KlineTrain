"""
实战页面 UI 美化优化 — 对比原型渲染器
左：当前实现（标签 9-10pt、Colors.grey）
右：优化方案（标签 11pt、fgMuted；数据 11-13pt w500/w600；tab figures）
"""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path

# 复用优化版的渲染函数
import sys
sys.path.insert(0, str(Path(__file__).parent))
from render_prototype import (
    render as render_optimized,
    font as font_loader,
    F_NAME_BOLD, F_NAME_REG, F_CODE, F_LABEL, F_DATA, F_DATA_MD, F_DATA_LG,
    F_PRICE_HUGE, F_CHANGE, F_CHANGE_PCT, F_PERIOD, F_MA,
    F_INDICATOR, F_INDICATOR_INFO, F_TRADE, F_CONTROL,
    F_HEADER, F_ASSET_PRIMARY, F_ASSET_SECONDARY, F_NAV, F_NAV_BOLD, F_STATUS,
    BG, SURFACE, BORDER, FG_STRONG, FG_MEDIUM, FG_MUTED, UP_RED, DOWN_GREEN,
    ACCENT, GRAY_100, GRAY_200, DEVICE_W, DEVICE_H, SCALE,
    text_w, text_h, vcenter, draw_hline, rounded_rect, draw_label_value,
)
from PIL import ImageFont

# ============================================================================
# 当前实现的"老字号"字体（更小）
# ============================================================================
F_OLD_NAME = font_loader("WorkSans-Bold.ttf", 12 * SCALE)
F_OLD_CODE = font_loader("WorkSans-Regular.ttf", 10 * SCALE)
F_OLD_LABEL = font_loader("WorkSans-Regular.ttf", 10 * SCALE)
F_OLD_DATA = font_loader("JetBrainsMono-Regular.ttf", 11 * SCALE)
F_OLD_PRICE = font_loader("JetBrainsMono-Bold.ttf", 18 * SCALE)
F_OLD_CHANGE = font_loader("JetBrainsMono-Bold.ttf", 12 * SCALE)
F_OLD_CHANGE_PCT = font_loader("JetBrainsMono-Regular.ttf", 10 * SCALE)
F_OLD_PERIOD = font_loader("WorkSans-Bold.ttf", 11 * SCALE)
F_OLD_MA = font_loader("JetBrainsMono-Regular.ttf", 10 * SCALE)
F_OLD_INDICATOR = font_loader("WorkSans-Regular.ttf", 10 * SCALE)
F_OLD_INDICATOR_INFO = font_loader("JetBrainsMono-Regular.ttf", 9 * SCALE)
F_OLD_TRADE = font_loader("WorkSans-Regular.ttf", 10 * SCALE)
F_OLD_CONTROL = font_loader("WorkSans-Regular.ttf", 8 * SCALE)
F_OLD_HEADER = font_loader("WorkSans-Regular.ttf", 9 * SCALE)
F_OLD_DATA_TBL = font_loader("JetBrainsMono-Regular.ttf", 10 * SCALE)
F_OLD_NAV = font_loader("WorkSans-Regular.ttf", 10 * SCALE)
F_OLD_NAV_BOLD = font_loader("WorkSans-Bold.ttf", 10 * SCALE)
F_OLD_PROGRESS = font_loader("WorkSans-Bold.ttf", 9 * SCALE)

# 老色（Colors.grey 等）
GREY_OLD = (158, 158, 158)  # Colors.grey 实际色值
GREY_OLD_LIGHT = (200, 200, 200)

# ============================================================================
# 当前实现渲染（旧字号、紧 padding、Colors.grey 标签）
# ============================================================================
PHONE_W = DEVICE_W * SCALE
PHONE_H = DEVICE_H * SCALE


def render_before():
    """按当前实现重绘（保留所有小字号/Colors.grey/紧 padding）"""
    img = Image.new("RGB", (PHONE_W, PHONE_H), BG)
    d = ImageDraw.Draw(img)

    # 状态栏
    d.rectangle([0, 0, PHONE_W, 47 * SCALE], fill=BG)
    d.text((24 * SCALE, vcenter(0, 47 * SCALE, text_h(d, "9:41", F_STATUS))
            ), "9:41", fill=FG_STRONG, font=F_STATUS)
    title = "K线训练营"
    tw = text_w(d, title, F_STATUS)
    d.text(((PHONE_W - tw) // 2, vcenter(0, 47 * SCALE, text_h(d, title, F_STATUS))
            ), title, fill=FG_STRONG, font=F_STATUS)
    # 右侧简略图标
    for i in range(4):
        x = PHONE_W - 24 * SCALE - 60 * SCALE + i * 5 * SCALE
        h = (3 + i * 2) * SCALE
        d.rounded_rectangle([x, 22 * SCALE - h, x + 3 * SCALE, 22 * SCALE],
                            radius=1, fill=FG_STRONG)
    d.rounded_rectangle([PHONE_W - 55 * SCALE, 12 * SCALE,
                         PHONE_W - 41 * SCALE, 26 * SCALE], radius=7, outline=FG_STRONG, width=2)
    d.ellipse([PHONE_W - 50 * SCALE, 16 * SCALE, PHONE_W - 46 * SCALE, 20 * SCALE], fill=FG_STRONG)
    d.rounded_rectangle([PHONE_W - 38 * SCALE, 16 * SCALE,
                         PHONE_W - 20 * SCALE, 22 * SCALE], radius=2, outline=FG_STRONG, width=1)
    d.rounded_rectangle([PHONE_W - 19 * SCALE, 18 * SCALE,
                         PHONE_W - 17 * SCALE, 20 * SCALE], radius=1, fill=FG_STRONG)

    y = 47 * SCALE

    # 1. 股票信息条（旧）
    y = draw_before_stock_info(d, y)

    # 2. 周期选择器（旧）
    y = draw_before_period(d, y)

    # 3. K线
    y = draw_before_kline(d, y)

    # 4. 控制按钮（旧）
    y = draw_before_control(d, y)

    # 5. 成交量
    y = draw_before_volume(d, y)

    # 6. MACD
    y = draw_before_macd(d, y)

    # 7. 交易按钮（旧）
    y = draw_before_trade(d, y)

    # 8. 资产信息（旧）
    y = draw_before_asset(d, y)

    # 9. 底部导航
    draw_before_nav(d, y)

    return img


def draw_before_stock_info(d, y):
    h = 64 * SCALE  # 旧版更紧凑
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad = 8 * SCALE

    # Row 1: 股票名 + 代码（旧：12pt + 10pt）
    r1_y = y + 4 * SCALE
    d.text((pad, r1_y), "北方导航", fill=FG_STRONG, font=F_OLD_NAME)
    code_x = pad + text_w(d, "北方导航", F_OLD_NAME) + 8 * SCALE
    d.text((code_x, r1_y + 1 * SCALE), "600435", fill=GREY_OLD, font=F_OLD_CODE)

    # Row 2: 6 列数据
    r2_y = y + 24 * SCALE
    col_w = (PHONE_W - pad * 2) / 6

    price = "6.74"
    d.text((pad, r2_y), price, fill=UP_RED, font=F_OLD_PRICE)
    px_w = text_w(d, price, F_OLD_PRICE)
    d.text((pad + px_w + 4 * SCALE, r2_y + 8 * SCALE), "开", fill=GREY_OLD, font=F_OLD_LABEL)
    ch = "+0.05"
    d.text((pad, r2_y + 24 * SCALE), ch, fill=UP_RED, font=F_OLD_CHANGE)
    d.text((pad + text_w(d, ch, F_OLD_CHANGE) + 4 * SCALE, r2_y + 28 * SCALE),
           "+0.75%", fill=UP_RED, font=F_OLD_CHANGE_PCT)

    col2_x = pad + col_w
    d.text((col2_x, r2_y), "高", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col2_x + text_w(d, "高", F_OLD_LABEL) + 4 * SCALE, r2_y - 1 * SCALE),
           "6.77", fill=FG_STRONG, font=F_OLD_DATA)
    d.text((col2_x, r2_y + 16 * SCALE), "低", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col2_x + text_w(d, "低", F_OLD_LABEL) + 4 * SCALE, r2_y + 15 * SCALE),
           "6.68", fill=FG_STRONG, font=F_OLD_DATA)

    col3_x = pad + col_w * 2
    d.text((col3_x, r2_y), "开", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col3_x + text_w(d, "开", F_OLD_LABEL) + 4 * SCALE, r2_y - 1 * SCALE),
           "6.68", fill=FG_STRONG, font=F_OLD_DATA)
    d.text((col3_x, r2_y + 16 * SCALE), "换", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col3_x + text_w(d, "换", F_OLD_LABEL) + 4 * SCALE, r2_y + 15 * SCALE),
           "0.39%", fill=FG_STRONG, font=F_OLD_DATA)

    col4_x = pad + col_w * 3
    d.text((col4_x, r2_y), "流通", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col4_x + text_w(d, "流通", F_OLD_LABEL) + 4 * SCALE, r2_y - 1 * SCALE),
           "99.50亿", fill=FG_STRONG, font=F_OLD_DATA)
    d.text((col4_x, r2_y + 16 * SCALE), "市值", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col4_x + text_w(d, "市值", F_OLD_LABEL) + 4 * SCALE, r2_y + 15 * SCALE),
           "35722", fill=FG_STRONG, font=F_OLD_DATA)

    col5_x = pad + col_w * 4
    d.text((col5_x, r2_y), "上证", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col5_x + text_w(d, "上证", F_OLD_LABEL) + 4 * SCALE, r2_y - 1 * SCALE),
           "-0.70%", fill=DOWN_GREEN, font=F_OLD_DATA)

    col6_x = pad + col_w * 5
    d.text((col6_x, r2_y), "量", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col6_x + text_w(d, "量", F_OLD_LABEL) + 4 * SCALE, r2_y - 1 * SCALE),
           "57606", fill=FG_STRONG, font=F_OLD_DATA)
    d.text((col6_x, r2_y + 16 * SCALE), "额", fill=GREY_OLD, font=F_OLD_LABEL)
    d.text((col6_x + text_w(d, "额", F_OLD_LABEL) + 4 * SCALE, r2_y + 15 * SCALE),
           "0.39亿", fill=FG_STRONG, font=F_OLD_DATA)

    return y + h


def draw_before_period(d, y):
    h = 32 * SCALE
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad = 16 * SCALE
    text_y = vcenter(y, h, text_h(d, "日K", F_OLD_PERIOD))

    d.text((pad, text_y), "日K", fill=ACCENT, font=F_OLD_PERIOD)
    arrow_x = pad + text_w(d, "日K", F_OLD_PERIOD) + 4 * SCALE
    d.polygon([(arrow_x, text_y + 4 * SCALE),
               (arrow_x + 8 * SCALE, text_y + 4 * SCALE),
               (arrow_x + 4 * SCALE, text_y + 10 * SCALE)],
              fill=ACCENT)

    ma_data = [("MA5", "6.66", (180, 160, 50)),
               ("MA10", "6.71", (140, 100, 180)),
               ("MA30", "6.66", (70, 130, 200))]
    right_x = PHONE_W - pad
    for label, val, color in reversed(ma_data):
        s = f"{label}:{val}"
        sw = text_w(d, s, F_OLD_MA)
        right_x -= sw
        d.text((right_x, ma_y_fix(ma_data, s, right_x, d, text_y)), s, fill=color, font=F_OLD_MA)
        right_x -= 10 * SCALE

    return y + h


def ma_y_fix(ma_data, s, right_x, d, base_y):
    return base_y


def draw_before_kline(d, y):
    h = 200 * SCALE  # 旧版 padding=4 占用更多
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad_l = 4 * SCALE
    pad_r = 36 * SCALE
    pad_t = 4 * SCALE
    pad_b = 18 * SCALE

    chart_x0 = pad_l
    chart_x1 = PHONE_W - pad_r
    chart_y0 = y + pad_t
    chart_y1 = y + h - pad_b

    grid_color = GRAY_200
    for i in range(1, 4):
        gy = chart_y0 + (chart_y1 - chart_y0) * i // 4
        d.line([(chart_x0, gy), (chart_x1, gy)], fill=grid_color, width=1)

    import random
    random.seed(42)
    n = 25
    base_price = 6.7
    prices = [base_price]
    for _ in range(n - 1):
        prices.append(prices[-1] + random.uniform(-0.12, 0.12))
    prices = [max(6.2, min(7.0, p)) for p in prices]
    ohlc = []
    for p in prices:
        o = p + random.uniform(-0.05, 0.05)
        c = p + random.uniform(-0.05, 0.05)
        h_ = max(o, c) + random.uniform(0.02, 0.08)
        l_ = min(o, c) - random.uniform(0.02, 0.08)
        ohlc.append((o, h_, l_, c))

    p_min = min(o[2] for o in ohlc)
    p_max = max(o[1] for o in ohlc)
    p_range = p_max - p_min
    p_min -= p_range * 0.05
    p_max += p_range * 0.05
    p_range = p_max - p_min

    candle_w = (chart_x1 - chart_x0) / n
    body_w = candle_w * 0.6

    def y_for(price):
        return chart_y1 - (price - p_min) / p_range * (chart_y1 - chart_y0)

    for i in range(5):
        p = p_min + p_range * i / 4
        yl = y_for(p)
        s = f"{p:.2f}"
        sw = text_w(d, s, F_OLD_MA)
        d.text((chart_x1 + 4 * SCALE, yl - 5 * SCALE), s, fill=FG_MUTED, font=F_OLD_MA)

    for i, (o, h_, l_, c) in enumerate(ohlc):
        cx = chart_x0 + candle_w * (i + 0.5)
        is_up = c >= o
        color = UP_RED if is_up else DOWN_GREEN
        d.line([(cx, y_for(h_)), (cx, y_for(l_))], fill=color, width=1)
        body_top = y_for(max(o, c))
        body_bot = y_for(min(o, c))
        if abs(body_top - body_bot) < 1:
            body_top = body_bot - 1
        d.rectangle([cx - body_w / 2, body_top, cx + body_w / 2, body_bot],
                    fill=color, outline=color)

    dates = ["05/20", "05/23", "05/27", "05/30", "06/03"]
    for i, dt in enumerate(dates):
        dx = chart_x0 + (chart_x1 - chart_x0) * i / (len(dates) - 1)
        d.text((dx - text_w(d, dt, F_OLD_MA) / 2, chart_y1 + 4 * SCALE),
               dt, fill=FG_MUTED, font=F_OLD_MA)

    return y + h


def draw_before_control(d, y):
    h = 32 * SCALE
    btn_size = 28 * SCALE
    icons = [("chevron_left", "左滑"), ("chevron_right", "右滑"),
             ("zoom_in", "放大"), ("zoom_out", "缩小")]

    pad = 12 * SCALE
    bx = pad
    for icon, label in icons:
        rounded_rect(d, [bx, y + 2 * SCALE, bx + btn_size, y + 2 * SCALE + btn_size],
                     radius=4, fill=GREY_OLD_LIGHT, outline=BORDER, width=1)
        cx = bx + btn_size // 2
        cy = y + 2 * SCALE + btn_size // 2 - 4 * SCALE
        if icon == "chevron_left":
            d.polygon([(cx + 3 * SCALE, cy - 5 * SCALE),
                       (cx - 3 * SCALE, cy),
                       (cx + 3 * SCALE, cy + 5 * SCALE)], fill=FG_STRONG)
        elif icon == "chevron_right":
            d.polygon([(cx - 3 * SCALE, cy - 5 * SCALE),
                       (cx + 3 * SCALE, cy),
                       (cx - 3 * SCALE, cy + 5 * SCALE)], fill=FG_STRONG)
        elif icon == "zoom_in":
            d.line([(cx - 5 * SCALE, cy), (cx + 5 * SCALE, cy)], fill=FG_STRONG, width=2)
            d.line([(cx, cy - 5 * SCALE), (cx, cy + 5 * SCALE)], fill=FG_STRONG, width=2)
        elif icon == "zoom_out":
            d.line([(cx - 5 * SCALE, cy), (cx + 5 * SCALE, cy)], fill=FG_STRONG, width=2)
        ty = y + 2 * SCALE + btn_size - 9 * SCALE
        tw = text_w(d, label, F_OLD_CONTROL)
        d.text((bx + (btn_size - tw) // 2, ty), label, fill=FG_MEDIUM, font=F_OLD_CONTROL)
        bx += btn_size + 4 * SCALE

    return y + h


def draw_before_volume(d, y):
    h = 90 * SCALE
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad = 8 * SCALE
    header_h = 22 * SCALE
    d.text((pad, y + 5 * SCALE), "成交量", fill=FG_STRONG, font=F_OLD_INDICATOR)
    d.text((pad + 60 * SCALE, y + 8 * SCALE), "量:5.76万", fill=GREY_OLD, font=F_OLD_INDICATOR_INFO)
    d.text((pad + 130 * SCALE, y + 8 * SCALE), "MA5:5.01", fill=GREY_OLD, font=F_OLD_INDICATOR_INFO)
    d.text((pad + 200 * SCALE, y + 8 * SCALE), "10:4.72", fill=GREY_OLD, font=F_OLD_INDICATOR_INFO)

    bar_y0 = y + header_h
    bar_y1 = y + h - 4 * SCALE
    bar_n = 25
    bar_w = (PHONE_W - pad * 2) / bar_n * 0.7
    bar_gap = (PHONE_W - pad * 2) / bar_n

    import random
    random.seed(11)
    bars = [random.uniform(0.2, 1.0) for _ in range(bar_n)]
    is_up = [random.random() > 0.45 for _ in range(bar_n)]
    bar_max = max(bars) * 1.1
    for i, v in enumerate(bars):
        bx = pad + bar_gap * (i + 0.15)
        bh = (v / bar_max) * (bar_y1 - bar_y0 - 4 * SCALE)
        color = UP_RED if is_up[i] else DOWN_GREEN
        d.rectangle([bx, bar_y1 - bh, bx + bar_w, bar_y1], fill=color)

    return y + h


def draw_before_macd(d, y):
    h = 84 * SCALE
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad = 8 * SCALE
    header_h = 22 * SCALE
    d.text((pad, y + 5 * SCALE), "MACD", fill=FG_STRONG, font=F_OLD_INDICATOR)
    d.text((pad + 50 * SCALE, y + 8 * SCALE), "(12,26,9)  MACD:-0.01  DIFF:0.02  DEA:0.02",
           fill=GREY_OLD, font=F_OLD_INDICATOR_INFO)

    chart_y0 = y + header_h
    chart_y1 = y + h - 4 * SCALE
    n = 25
    bar_w = (PHONE_W - pad * 2) / n * 0.7
    bar_gap = (PHONE_W - pad * 2) / n

    import random
    random.seed(23)
    macd_vals = [random.uniform(-0.05, 0.05) for _ in range(n)]
    diff_vals = [sum(macd_vals[:i + 1]) * 0.3 for i in range(n)]
    dea_vals = [d * 0.7 for d in diff_vals]

    all_vals = macd_vals + diff_vals + dea_vals
    v_min = min(all_vals) - 0.02
    v_max = max(all_vals) + 0.02
    zero_y = chart_y1 - (0 - v_min) / (v_max - v_min) * (chart_y1 - chart_y0 - 4 * SCALE)

    d.line([(pad, zero_y), (PHONE_W - pad, zero_y)], fill=GRAY_200, width=1)

    for i, v in enumerate(macd_vals):
        bx = pad + bar_gap * (i + 0.15)
        vy = zero_y - v / (v_max - v_min) * (chart_y1 - chart_y0 - 4 * SCALE)
        color = UP_RED if v >= 0 else DOWN_GREEN
        top = min(zero_y, vy)
        bot = max(zero_y, vy)
        d.rectangle([bx, top, bx + bar_w, bot], fill=color)

    def to_y(v):
        return zero_y - v / (v_max - v_min) * (chart_y1 - chart_y0 - 4 * SCALE)

    diff_pts = [(pad + bar_gap * (i + 0.5), to_y(v)) for i, v in enumerate(diff_vals)]
    dea_pts = [(pad + bar_gap * (i + 0.5), to_y(v)) for i, v in enumerate(dea_vals)]
    for pts in [diff_pts, dea_pts]:
        for i in range(len(pts) - 1):
            d.line([pts[i], pts[i + 1]],
                   fill=(180, 100, 100) if pts is diff_pts else (100, 130, 180),
                   width=1)

    return y + h


def draw_before_trade(d, y):
    h = 36 * SCALE
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y, color=BORDER, width=1)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad_h = 4 * SCALE
    pad_v = 2 * SCALE

    btn_y = y + pad_v
    btn_h = h - pad_v * 2
    progress_w = 50 * SCALE
    avail = PHONE_W - pad_h * 2
    btn_w = (avail - progress_w - 4 * SCALE) / 5

    buttons = [("换股", SURFACE, GREY_OLD, BORDER),
               ("条件单", SURFACE, GREY_OLD, BORDER),
               ("买入", UP_RED, (255, 255, 255), None),
               ("卖出", DOWN_GREEN, (255, 255, 255), None)]

    bx = pad_h
    for label, bg, fg, bd in buttons:
        if bd:
            rounded_rect(d, [bx, btn_y, bx + btn_w, btn_y + btn_h], radius=4, fill=bg, outline=bd, width=1)
        else:
            rounded_rect(d, [bx, btn_y, bx + btn_w, btn_y + btn_h], radius=4, fill=bg)
        ty = vcenter(btn_y, btn_h, text_h(d, label, F_OLD_TRADE))
        d.text((bx + (btn_w - text_w(d, label, F_OLD_TRADE)) // 2, ty),
               label, fill=fg, font=F_OLD_TRADE)
        bx += btn_w + 1 * SCALE

    px = bx + 1 * SCALE
    rounded_rect(d, [px, btn_y, px + progress_w, btn_y + btn_h], radius=4,
                 fill=BG, outline=BORDER, width=1)
    ptx = px + progress_w // 2
    pty = vcenter(btn_y, btn_h, text_h(d, "106天", F_OLD_PROGRESS))
    d.text((ptx - text_w(d, "106天", F_OLD_PROGRESS) // 2, pty),
           "106天", fill=ACCENT, font=F_OLD_PROGRESS)

    nx = px + progress_w + 1 * SCALE
    nw = PHONE_W - pad_h - nx
    rounded_rect(d, [nx, btn_y, nx + nw, btn_y + btn_h], radius=4, fill=ACCENT)
    ty = vcenter(btn_y, btn_h, text_h(d, "下一步", F_OLD_TRADE))
    d.text((nx + (nw - text_w(d, "下一步", F_OLD_TRADE)) // 2, ty),
           "下一步", fill=(255, 255, 255), font=F_OLD_TRADE)

    return y + h


def draw_before_asset(d, y):
    h = 50 * SCALE
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y, color=BORDER, width=1)

    pad = 6 * SCALE
    col_w = (PHONE_W - pad * 2) / 6
    headers = ["市值", "盈亏", "持仓/可用", "成本/现价", "总资产/可用", "总盈亏"]

    ry = y + 3 * SCALE
    for i, hh in enumerate(headers):
        cx = pad + col_w * (i + 0.5)
        hw = text_w(d, hh, F_OLD_HEADER)
        d.text((cx - hw / 2, ry), hh, fill=GREY_OLD, font=F_OLD_HEADER)

    ry = y + 18 * SCALE
    r2 = [("35722", FG_STRONG), ("410", UP_RED), ("5300", FG_STRONG),
          ("6.663", FG_STRONG), ("54008", FG_STRONG), ("4008", UP_RED)]
    for i, (v, c) in enumerate(r2):
        cx = pad + col_w * (i + 0.5)
        vw = text_w(d, v, F_OLD_DATA_TBL)
        d.text((cx - vw / 2, ry), v, fill=c, font=F_OLD_DATA_TBL)

    ry = y + 34 * SCALE
    r3 = [("--", FG_STRONG), ("1.16%", UP_RED), ("5300", FG_STRONG),
          ("6.740", FG_STRONG), ("18286", FG_STRONG), ("+8.02%", UP_RED)]
    for i, (v, c) in enumerate(r3):
        cx = pad + col_w * (i + 0.5)
        vw = text_w(d, v, F_OLD_DATA_TBL)
        d.text((cx - vw / 2, ry), v, fill=c, font=F_OLD_DATA_TBL)

    return y + h


def draw_before_nav(d, y):
    h = 83 * SCALE
    d.rectangle([0, y, PHONE_W, y + h], fill=SURFACE)
    draw_hline(d, y, color=BORDER, width=1)

    tabs = [("home", "首页", False),
            ("training", "训练", True),
            ("records", "记录", False),
            ("arena", "竞技", False),
            ("market", "行情", False),
            ("mine", "我的", False)]
    tab_w = PHONE_W / len(tabs)
    cy = y + 14 * SCALE

    for i, (icon, label, active) in enumerate(tabs):
        tx = tab_w * (i + 0.5)
        color = ACCENT if active else GREY_OLD
        s = 22 * SCALE
        if icon == "home":
            d.polygon([(tx - s / 2, cy + 2 * SCALE), (tx, cy - s / 2),
                       (tx + s / 2, cy + 2 * SCALE)], outline=color, width=2)
            d.rectangle([tx - s / 3, cy + 2 * SCALE, tx + s / 3, cy + s / 2 + 1 * SCALE],
                        outline=color, width=2)
        elif icon == "training":
            for dx in [-s / 3, 0, s / 3]:
                d.ellipse([tx + dx - 3 * SCALE, cy + 2 * SCALE,
                           tx + dx + 3 * SCALE, cy + 8 * SCALE], outline=color, width=2)
        elif icon == "records":
            for i2 in range(3):
                d.line([(tx - s / 2 + 2 * SCALE, cy + 3 * SCALE + i2 * 5 * SCALE),
                        (tx + s / 2 - 2 * SCALE, cy + 3 * SCALE + i2 * 5 * SCALE)],
                       fill=color, width=2)
        elif icon == "arena":
            d.arc([tx - s / 2 + 2 * SCALE, cy - 2 * SCALE, tx + s / 2 - 2 * SCALE, cy + s / 2],
                  start=0, end=180, fill=color, width=2)
            d.line([(tx - 3 * SCALE, cy + s / 2 - 2 * SCALE),
                    (tx - 3 * SCALE, cy + s / 2 + 2 * SCALE)], fill=color, width=2)
            d.line([(tx + 3 * SCALE, cy + s / 2 - 2 * SCALE),
                    (tx + 3 * SCALE, cy + s / 2 + 2 * SCALE)], fill=color, width=2)
            d.rectangle([tx - 6 * SCALE, cy + s / 2 + 2 * SCALE, tx + 6 * SCALE, cy + s / 2 + 6 * SCALE],
                        fill=color)
        elif icon == "market":
            for i2, hh in enumerate([8, 5, 12, 7]):
                bx = tx - 8 * SCALE + i2 * 5 * SCALE
                c2 = UP_RED if i2 % 2 == 0 else DOWN_GREEN
                d.line([(bx, cy - 2 * SCALE), (bx, cy + 14 * SCALE - hh * SCALE)], fill=c2, width=2)
                d.rectangle([bx - 1.5 * SCALE, cy + 14 * SCALE - hh * SCALE - 4 * SCALE,
                             bx + 1.5 * SCALE, cy + 14 * SCALE - hh * SCALE], fill=c2)
        elif icon == "mine":
            d.ellipse([tx - 5 * SCALE, cy - 2 * SCALE, tx + 5 * SCALE, cy + 8 * SCALE],
                      outline=color, width=2)
            d.arc([tx - 9 * SCALE, cy + 6 * SCALE, tx + 9 * SCALE, cy + 22 * SCALE],
                  start=200, end=340, fill=color, width=2)

        f = F_OLD_NAV_BOLD if active else F_OLD_NAV
        col = ACCENT if active else GREY_OLD
        tw = text_w(d, label, f)
        ly = cy + 22 * SCALE
        d.text((tx - tw / 2, ly), label, fill=col, font=f)

    hi_w = 134 * SCALE
    hi_h = 5 * SCALE
    hi_x = (PHONE_W - hi_w) // 2
    hi_y = y + h - 9 * SCALE
    rounded_rect(d, [hi_x, hi_y, hi_x + hi_w, hi_y + hi_h], radius=3, fill=FG_STRONG)


# ============================================================================
# 对比图渲染
# ============================================================================
def render_comparison(after_img=None):
    if after_img is None:
        after_img = render_prototype.render_returning_image()
    before_img = render_before()

    out = Path("/Users/lin/dev/KlineTrain/docs/features/实战模块/prototype")
    out.mkdir(parents=True, exist_ok=True)

    # 合成对比图（左右拼接 + 标签）
    gap = 24 * SCALE
    label_h = 56 * SCALE
    canvas_w = PHONE_W * 2 + gap * 3
    canvas_h = PHONE_H + label_h + gap * 2

    canvas = Image.new("RGB", (canvas_w, canvas_h), (245, 243, 241))
    cd = ImageDraw.Draw(canvas)

    # 标签
    f_title = font_loader("WorkSans-Bold.ttf", 24 * SCALE)
    f_sub = font_loader("WorkSans-Regular.ttf", 13 * SCALE)

    title = "BEFORE"
    tw = text_w(cd, title, f_title)
    cd.text((gap + (PHONE_W - tw) // 2, 16 * SCALE), title, fill=(80, 80, 80), font=f_title)
    sub = "当前实现 · 标签 9-10pt Colors.grey"
    sw = text_w(cd, sub, f_sub)
    cd.text((gap + (PHONE_W - sw) // 2, 16 * SCALE + 32 * SCALE), sub,
            fill=(130, 130, 130), font=f_sub)

    title2 = "AFTER"
    tw = text_w(cd, title2, f_title)
    cd.text((gap * 2 + PHONE_W + (PHONE_W - tw) // 2, 16 * SCALE),
            title2, fill=(150, 90, 55), font=f_title)
    sub2 = "优化方案 · 标签 11pt fgMuted · 数据 tabular · 4dp 节奏"
    sw = text_w(cd, sub2, f_sub)
    cd.text((gap * 2 + PHONE_W + (PHONE_W - sw) // 2, 16 * SCALE + 32 * SCALE),
            sub2, fill=(130, 130, 130), font=f_sub)

    # 拼接
    canvas.paste(before_img, (gap, label_h + gap))
    canvas.paste(after_img, (gap * 2 + PHONE_W, label_h + gap))

    # 边框（轻）
    for x in [gap - 1, gap * 2 + PHONE_W - 1]:
        cd.rectangle([x, label_h + gap - 1, x + PHONE_W + 2, label_h + gap + PHONE_H + 2],
                     outline=(200, 200, 200), width=1)

    out_path = out / "battle_screen_comparison.png"
    canvas.save(out_path, "PNG", optimize=True)
    print(f"✓ 已生成对比图：{out_path}")
    print(f"  尺寸：{canvas_w}x{canvas_h}")


# 重构 render() 让其能返回 Image
def _patched_render():
    from render_prototype import render as orig_render
    import render_prototype as rp
    # 临时替换 render 内部写入磁盘逻辑
    import io

    img = Image.new("RGB", (PHONE_W, PHONE_H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, PHONE_W, 47 * SCALE], fill=BG)

    # 状态栏
    from render_prototype import draw_status_bar
    draw_status_bar(d)

    y = 47 * SCALE
    y = rp.draw_stock_info_bar(d, y)
    y = rp.draw_period_selector(d, y)
    y = rp.draw_kline_chart(d, y)
    y = rp.draw_control_buttons(d, y)
    y = rp.draw_volume_chart(d, y)
    y = rp.draw_macd_chart(d, y)
    y = rp.draw_trade_buttons(d, y)
    y = rp.draw_asset_info(d, y)
    rp.draw_bottom_nav(d, y)

    return img


# 给 render_prototype 加一个返回 Image 的便利函数
def _attach_return():
    import render_prototype as rp
    if not hasattr(rp, "render_returning_image"):
        def render_returning_image():
            img = Image.new("RGB", (rp.W, rp.H), rp.BG)
            d = ImageDraw.Draw(img)
            d.rectangle([0, 0, rp.W, rp.H * 1 // 10], fill=rp.BG)
            rp.draw_status_bar(d)
            y = 47 * rp.SCALE
            y = rp.draw_stock_info_bar(d, y)
            y = rp.draw_period_selector(d, y)
            y = rp.draw_kline_chart(d, y)
            y = rp.draw_control_buttons(d, y)
            y = rp.draw_volume_chart(d, y)
            y = rp.draw_macd_chart(d, y)
            y = rp.draw_trade_buttons(d, y)
            y = rp.draw_asset_info(d, y)
            rp.draw_bottom_nav(d, y)
            return img
        rp.render_returning_image = render_returning_image


_attach_return()


if __name__ == "__main__":
    # 重新生成优化版（直接用内部 render）
    import importlib
    import render_prototype
    importlib.reload(render_prototype)
    render_prototype.render()

    # 单独保存 after PNG（用已 attach 的 render_returning_image）
    after = render_prototype.render_returning_image()
    after.save("/Users/lin/dev/KlineTrain/docs/features/实战模块/prototype/battle_screen_after.png",
               "PNG", optimize=True)
    print(f"✓ 已生成：battle_screen_after.png ({after.size[0]}x{after.size[1]})")

    # 生成 before PNG
    before = render_before()
    before.save("/Users/lin/dev/KlineTrain/docs/features/实战模块/prototype/battle_screen_before.png",
                "PNG", optimize=True)
    print(f"✓ 已生成：battle_screen_before.png ({before.size[0]}x{before.size[1]})")

    # 生成对比图
    render_comparison(after)
