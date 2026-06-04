"""
实战页面 UI 美化优化 — 高保真原型渲染器

按照"数据制图学"设计哲学，输出 780x1688 (2x of 390x844) PNG 原型图。
对应 docs/features/实战模块/实战页面UI美化优化_技术方案.md。
"""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
import math
import random

# ============================================================================
# 设计 token（来自技术方案 §3.1 / §3.2）
# ============================================================================

# 品牌 / 主题
BG = (247, 245, 243)        # #F7F5F3 主背景
SURFACE = (252, 251, 250)    # #FCFBFA 卡片背景
BORDER = (227, 224, 220)     # #E3E0DC 0.5px 边线
BORDER_DARK = (180, 178, 176)

# 文本层级（核心：对比度均达 AA）
FG_STRONG = (31, 29, 27)     # #1F1D1B 主文本 ~14.5:1
FG_MEDIUM = (89, 85, 82)     # #595552 副数据 ~8:1
FG_MUTED = (122, 118, 114)   # #7A7672 标签 ~4.6:1 ✓ AA

# 行情色（中国市场：红涨绿跌）
UP_RED = (214, 69, 69)       # #D64545
DOWN_GREEN = (46, 158, 90)   # #2E9E5A
DOWN_GREEN_FILL = (46, 158, 90)
UP_RED_FILL = (214, 69, 69)

# 强调
ACCENT = (150, 90, 55)       # 棕色强调
WARN_AMBER = (204, 138, 31)  # 警示

# 中性灰
GRAY_50 = (250, 249, 247)
GRAY_100 = (243, 241, 239)
GRAY_200 = (235, 232, 228)

# iPhone 设备
DEVICE_W = 390
DEVICE_H = 844
SCALE = 2
W = DEVICE_W * SCALE
H = DEVICE_H * SCALE

# 字体路径
FONT_DIR = Path("/Users/lin/dev/KlineTrain/.agents/skills/canvas-design/canvas-fonts")


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    """加载指定字体"""
    return ImageFont.truetype(str(FONT_DIR / name), size)


# 字体
F_NAME_BOLD = font("WorkSans-Bold.ttf", 14 * SCALE)
F_NAME_REG = font("WorkSans-Regular.ttf", 12 * SCALE)
F_CODE = font("WorkSans-Regular.ttf", 11 * SCALE)
F_LABEL = font("WorkSans-Regular.ttf", 11 * SCALE)
F_DATA = font("JetBrainsMono-Bold.ttf", 11 * SCALE)
F_DATA_MD = font("JetBrainsMono-Bold.ttf", 12 * SCALE)
F_DATA_LG = font("JetBrainsMono-Bold.ttf", 13 * SCALE)
F_PRICE_HUGE = font("JetBrainsMono-Bold.ttf", 18 * SCALE)
F_CHANGE = font("JetBrainsMono-Bold.ttf", 12 * SCALE)
F_CHANGE_PCT = font("JetBrainsMono-Bold.ttf", 11 * SCALE)
F_PERIOD = font("WorkSans-Bold.ttf", 12 * SCALE)
F_MA = font("JetBrainsMono-Regular.ttf", 10 * SCALE)
F_INDICATOR = font("WorkSans-Regular.ttf", 10 * SCALE)
F_INDICATOR_INFO = font("JetBrainsMono-Regular.ttf", 9 * SCALE)
F_TRADE = font("WorkSans-Medium.ttf" if (FONT_DIR / "WorkSans-Medium.ttf").exists()
                else "WorkSans-Bold.ttf", 10 * SCALE)
F_CONTROL = font("WorkSans-Bold.ttf", 10 * SCALE)
F_HEADER = font("WorkSans-Bold.ttf", 11 * SCALE)
F_ASSET_PRIMARY = font("JetBrainsMono-Bold.ttf", 13 * SCALE)
F_ASSET_SECONDARY = font("JetBrainsMono-Regular.ttf", 12 * SCALE)
F_NAV = font("WorkSans-Regular.ttf", 10 * SCALE)
F_NAV_BOLD = font("WorkSans-Bold.ttf", 10 * SCALE)
F_STATUS = font("WorkSans-Bold.ttf", 15 * SCALE)


# ============================================================================
# 工具
# ============================================================================

def with_tabular(font_obj):
    """模拟 tabular figures — JetBrainsMono 默认即等宽，无需特殊处理"""
    return font_obj


def text_w(draw: ImageDraw.ImageDraw, s: str, f) -> int:
    bbox = draw.textbbox((0, 0), s, font=f)
    return bbox[2] - bbox[0]


def text_h(draw: ImageDraw.ImageDraw, s: str, f) -> int:
    bbox = draw.textbbox((0, 0), s, font=f)
    return bbox[3] - bbox[1]


def vcenter(y_top, h_total, text_height):
    return y_top + (h_total - text_height) // 2 - 2


def draw_hline(d: ImageDraw.ImageDraw, y, x0=0, x1=None, color=BORDER, width=1):
    if x1 is None:
        x1 = W
    d.line([(x0, y), (x1, y)], fill=color, width=width)


def rounded_rect(d, box, radius, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


# ============================================================================
# 渲染
# ============================================================================

def render():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)

    # 状态栏背景
    d.rectangle([0, 0, W, 47 * SCALE], fill=BG)

    # 状态栏内容
    draw_status_bar(d)

    # 内容起点
    y = 47 * SCALE

    # 1. 股票信息条
    y = draw_stock_info_bar(d, y)

    # 2. 周期选择器
    y = draw_period_selector(d, y)

    # 3. K 线主图
    y = draw_kline_chart(d, y)

    # 4. 控制按钮
    y = draw_control_buttons(d, y)

    # 5. 成交量指标
    y = draw_volume_chart(d, y)

    # 6. MACD 指标
    y = draw_macd_chart(d, y)

    # 7. 交易按钮
    y = draw_trade_buttons(d, y)

    # 8. 资产信息表
    y = draw_asset_info(d, y)

    # 9. 底部导航
    draw_bottom_nav(d, y)

    # 输出
    out = Path("/Users/lin/dev/KlineTrain/docs/features/实战模块/prototype")
    out.mkdir(parents=True, exist_ok=True)
    out_path = out / "battle_screen_optimized.png"
    img.save(out_path, "PNG", optimize=True)
    print(f"✓ 已生成：{out_path}")
    print(f"  尺寸：{W}x{H} ({DEVICE_W}x{DEVICE_H} @{SCALE}x)")


# ----------------------------------------------------------------------------
# 状态栏
# ----------------------------------------------------------------------------
def draw_status_bar(d):
    # 时间 9:41（左）
    d.text((24 * SCALE, vcenter(0, 47 * SCALE, text_h(d, "9:41", F_STATUS)),
            ), "9:41", fill=FG_STRONG, font=F_STATUS)
    # 标题居中
    title = "K线训练营"
    tw = text_w(d, title, F_STATUS)
    d.text(((W - tw) // 2, vcenter(0, 47 * SCALE, text_h(d, title, F_STATUS))
            ), title, fill=FG_STRONG, font=F_STATUS)
    # 右侧信号/wifi/电池
    right_x = W - 24 * SCALE
    # 信号点（4 个递增小条）
    for i in range(4):
        x = right_x - 60 * SCALE + i * 5 * SCALE
        h = (3 + i * 2) * SCALE
        d.rounded_rectangle([x, 22 * SCALE - h, x + 3 * SCALE, 22 * SCALE],
                            radius=1, fill=FG_STRONG)
    # WiFi
    wifi_x = right_x - 35 * SCALE
    d.arc([wifi_x, 12 * SCALE, wifi_x + 14 * SCALE, 26 * SCALE],
          start=200, end=340, fill=FG_STRONG, width=2)
    d.ellipse([wifi_x + 5 * SCALE, 16 * SCALE, wifi_x + 9 * SCALE, 20 * SCALE],
              fill=FG_STRONG)
    # 电池
    bat_x = right_x - 20 * SCALE
    d.rounded_rectangle([bat_x, 16 * SCALE, bat_x + 18 * SCALE, 22 * SCALE],
                        radius=2, outline=FG_STRONG, width=1)
    d.rounded_rectangle([bat_x + 18 * SCALE, 18 * SCALE, bat_x + 20 * SCALE, 20 * SCALE],
                        radius=1, fill=FG_STRONG)
    d.rounded_rectangle([bat_x + 1 * SCALE, 17 * SCALE, bat_x + 16 * SCALE, 21 * SCALE],
                        radius=1, fill=FG_STRONG)


# ----------------------------------------------------------------------------
# 股票信息条
# ----------------------------------------------------------------------------
def draw_stock_info_bar(d, y):
    h = 78 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad = 12 * SCALE

    # Row 1: 股票名 + 代码
    r1_y = y + 8 * SCALE
    d.text((pad, r1_y), "北方导航", fill=FG_STRONG, font=F_NAME_BOLD)
    code_x = pad + text_w(d, "北方导航", F_NAME_BOLD) + 10 * SCALE
    d.text((code_x, r1_y + 3 * SCALE), "600435", fill=FG_MUTED, font=F_CODE)

    # Row 2: 6 列数据
    r2_y = y + 36 * SCALE
    col_w = (W - pad * 2) / 6

    # 列 1: 当前价 + 涨跌幅
    price = "6.74"
    d.text((pad, r2_y), price, fill=UP_RED, font=F_PRICE_HUGE)
    px_w = text_w(d, price, F_PRICE_HUGE)
    # 开/收 标签
    d.text((pad + px_w + 4 * SCALE, r2_y + 6 * SCALE), "开", fill=FG_MUTED, font=F_LABEL)
    # 涨幅
    ch = "+0.05"
    ch_pct = "+0.75%"
    d.text((pad, r2_y + 24 * SCALE), ch, fill=UP_RED, font=F_CHANGE)
    d.text((pad + text_w(d, ch, F_CHANGE) + 4 * SCALE, r2_y + 26 * SCALE),
           ch_pct, fill=UP_RED, font=F_CHANGE_PCT)

    # 列 2: 高 / 低
    col2_x = pad + col_w
    draw_label_value(d, col2_x, r2_y, "高", "6.77")
    draw_label_value(d, col2_x, r2_y + 18 * SCALE, "低", "6.68")

    # 列 3: 开 / 换
    col3_x = pad + col_w * 2
    draw_label_value(d, col3_x, r2_y, "开", "6.68")
    draw_label_value(d, col3_x, r2_y + 18 * SCALE, "换", "0.39%")

    # 列 4: 流通 / 市值
    col4_x = pad + col_w * 3
    draw_label_value(d, col4_x, r2_y, "流通", "99.50亿")
    draw_label_value(d, col4_x, r2_y + 18 * SCALE, "市值", "35722")

    # 列 5: 上证
    col5_x = pad + col_w * 4
    d.text((col5_x, r2_y), "上证", fill=FG_MUTED, font=F_LABEL)
    sh = "-0.70%"
    d.text((col5_x + text_w(d, "上证", F_LABEL) + 4 * SCALE, r2_y - 1 * SCALE),
           sh, fill=DOWN_GREEN, font=F_DATA)

    # 列 6: 量 / 额
    col6_x = pad + col_w * 5
    draw_label_value(d, col6_x, r2_y, "量", "57606")
    draw_label_value(d, col6_x, r2_y + 18 * SCALE, "额", "0.39亿")

    return y + h


def draw_label_value(d, x, y, label, value, value_color=FG_STRONG):
    d.text((x, y), label, fill=FG_MUTED, font=F_LABEL)
    lw = text_w(d, label, F_LABEL)
    d.text((x + lw + 4 * SCALE, y - 1 * SCALE), value, fill=value_color, font=F_DATA)


# ----------------------------------------------------------------------------
# 周期选择器
# ----------------------------------------------------------------------------
def draw_period_selector(d, y):
    h = 30 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad = 12 * SCALE
    text_y = vcenter(y, h, text_h(d, "日K", F_PERIOD))

    d.text((pad, text_y), "日K", fill=ACCENT, font=F_PERIOD)
    # 下拉箭头
    arrow_x = pad + text_w(d, "日K", F_PERIOD) + 4 * SCALE
    d.polygon([(arrow_x, text_y + 4 * SCALE),
               (arrow_x + 8 * SCALE, text_y + 4 * SCALE),
               (arrow_x + 4 * SCALE, text_y + 10 * SCALE)],
              fill=ACCENT)

    # 右侧 MA 值
    ma_y = text_y
    ma_data = [("MA5", "6.66", (180, 160, 50)),  # 黄
               ("MA10", "6.71", (140, 100, 180)),  # 紫
               ("MA30", "6.66", (70, 130, 200))]  # 蓝

    # 从右向左布局
    right_x = W - pad
    for label, val, color in reversed(ma_data):
        s = f"{label}:{val}"
        sw = text_w(d, s, F_MA)
        right_x -= sw
        d.text((right_x, ma_y), s, fill=color, font=F_MA)
        right_x -= 10 * SCALE

    return y + h


# ----------------------------------------------------------------------------
# K 线主图
# ----------------------------------------------------------------------------
def draw_kline_chart(d, y):
    h = 240 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad_l = 8 * SCALE
    pad_r = 36 * SCALE  # Y 轴空间
    pad_t = 8 * SCALE
    pad_b = 18 * SCALE  # X 轴空间

    chart_x0 = pad_l
    chart_x1 = W - pad_r
    chart_y0 = y + pad_t
    chart_y1 = y + h - pad_b

    # 网格
    grid_color = GRAY_200
    for i in range(1, 4):
        gy = chart_y0 + (chart_y1 - chart_y0) * i // 4
        d.line([(chart_x0, gy), (chart_x1, gy)], fill=grid_color, width=1)

    # 生成 K 线数据（25 根）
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

    # Y 轴价格标签
    for i in range(5):
        p = p_min + p_range * i / 4
        yl = y_for(p)
        s = f"{p:.2f}"
        sw = text_w(d, s, F_MA)
        d.text((chart_x1 + 4 * SCALE, yl - 5 * SCALE), s, fill=FG_MUTED, font=F_MA)

    # 绘制 K 线
    for i, (o, h_, l_, c) in enumerate(ohlc):
        cx = chart_x0 + candle_w * (i + 0.5)
        is_up = c >= o
        color = UP_RED if is_up else DOWN_GREEN

        # 影线
        d.line([(cx, y_for(h_)), (cx, y_for(l_))], fill=color, width=1)

        # 实体
        body_top = y_for(max(o, c))
        body_bot = y_for(min(o, c))
        if abs(body_top - body_bot) < 1:
            body_top = body_bot - 1
        d.rectangle([cx - body_w / 2, body_top, cx + body_w / 2, body_bot],
                    fill=color, outline=color)

    # 最高价标注
    max_idx = max(range(n), key=lambda i: ohlc[i][1])
    max_p = ohlc[max_idx][1]
    max_cx = chart_x0 + candle_w * (max_idx + 0.5)
    max_cy = y_for(max_p) - 8 * SCALE
    s = f"{max_p:.2f}"
    sw = text_w(d, s, F_DATA)
    rounded_rect(d, [max_cx - sw / 2 - 4 * SCALE, max_cy - 6 * SCALE,
                     max_cx + sw / 2 + 4 * SCALE, max_cy + 10 * SCALE],
                 radius=3, fill=UP_RED)
    d.text((max_cx - sw / 2, max_cy - 3 * SCALE), s, fill=(255, 255, 255), font=F_DATA)

    # 最低价标注
    min_idx = min(range(n), key=lambda i: ohlc[i][2])
    min_p = ohlc[min_idx][2]
    min_cx = chart_x0 + candle_w * (min_idx + 0.5)
    min_cy = y_for(min_p) + 8 * SCALE
    s = f"{min_p:.2f}"
    sw = text_w(d, s, F_DATA)
    rounded_rect(d, [min_cx - sw / 2 - 4 * SCALE, min_cy - 6 * SCALE,
                     min_cx + sw / 2 + 4 * SCALE, min_cy + 10 * SCALE],
                 radius=3, fill=DOWN_GREEN)
    d.text((min_cx - sw / 2, min_cy - 3 * SCALE), s, fill=(255, 255, 255), font=F_DATA)

    # X 轴日期（取 5 个等距）
    dates = ["05/20", "05/23", "05/27", "05/30", "06/03"]
    for i, dt in enumerate(dates):
        dx = chart_x0 + (chart_x1 - chart_x0) * i / (len(dates) - 1)
        d.text((dx - text_w(d, dt, F_MA) / 2, chart_y1 + 4 * SCALE),
               dt, fill=FG_MUTED, font=F_MA)

    return y + h


# ----------------------------------------------------------------------------
# 控制按钮
# ----------------------------------------------------------------------------
def draw_control_buttons(d, y):
    h = 36 * SCALE
    pad_h = 12 * SCALE
    pad_v = 4 * SCALE

    # 4 个按钮 + 右侧"适配高度" 选项
    btn_size = 28 * SCALE
    icons = [("chevron_left", "左滑"), ("chevron_right", "右滑"),
             ("zoom_in", "放大"), ("zoom_out", "缩小")]

    # 从左到右排列
    bx = pad_h
    for icon, label in icons:
        draw_control_button(d, bx, y + pad_v, btn_size, icon, label)
        bx += btn_size + 4 * SCALE

    return y + h


def draw_control_button(d, x, y, size, icon, label):
    rounded_rect(d, [x, y, x + size, y + size], radius=6, fill=GRAY_100,
                 outline=BORDER, width=1)
    # 图标
    cx = x + size // 2
    cy = y + size // 2 - 4 * SCALE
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
    # 标签
    ty = y + size - 11 * SCALE
    tw = text_w(d, label, F_CONTROL)
    d.text((x + (size - tw) // 2, ty), label, fill=FG_MEDIUM, font=F_CONTROL)


# ----------------------------------------------------------------------------
# 成交量
# ----------------------------------------------------------------------------
def draw_volume_chart(d, y):
    h = 96 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad_h = 8 * SCALE

    # Header
    header_h = 22 * SCALE
    d.text((pad_h, y + 5 * SCALE), "成交量", fill=FG_STRONG, font=F_INDICATOR)
    d.text((pad_h + 60 * SCALE, y + 7 * SCALE), "量:5.76万", fill=FG_MUTED, font=F_INDICATOR_INFO)
    d.text((pad_h + 130 * SCALE, y + 7 * SCALE), "MA5:5.01", fill=FG_MUTED, font=F_INDICATOR_INFO)
    d.text((pad_h + 200 * SCALE, y + 7 * SCALE), "10:4.72", fill=FG_MUTED, font=F_INDICATOR_INFO)

    # 柱图
    bar_y0 = y + header_h
    bar_y1 = y + h - 4 * SCALE
    bar_n = 25
    bar_w = (W - pad_h * 2) / bar_n * 0.7
    bar_gap = (W - pad_h * 2) / bar_n

    random.seed(11)
    bars = [random.uniform(0.2, 1.0) for _ in range(bar_n)]
    # 同步 K 线的红绿
    is_up = [random.random() > 0.45 for _ in range(bar_n)]

    bar_max = max(bars) * 1.1
    for i, v in enumerate(bars):
        bx = pad_h + bar_gap * (i + 0.15)
        bh = (v / bar_max) * (bar_y1 - bar_y0 - 4 * SCALE)
        color = UP_RED if is_up[i] else DOWN_GREEN
        d.rectangle([bx, bar_y1 - bh, bx + bar_w, bar_y1], fill=color)

    return y + h


# ----------------------------------------------------------------------------
# MACD
# ----------------------------------------------------------------------------
def draw_macd_chart(d, y):
    h = 88 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad_h = 8 * SCALE

    # Header
    header_h = 22 * SCALE
    d.text((pad_h, y + 5 * SCALE), "MACD", fill=FG_STRONG, font=F_INDICATOR)
    info = "(12,26,9)  MACD:-0.01  DIFF:0.02  DEA:0.02"
    d.text((pad_h + 60 * SCALE, y + 7 * SCALE), info, fill=FG_MUTED, font=F_INDICATOR_INFO)

    # MACD 柱 + 双线
    chart_y0 = y + header_h
    chart_y1 = y + h - 4 * SCALE
    n = 25
    bar_w = (W - pad_h * 2) / n * 0.7
    bar_gap = (W - pad_h * 2) / n

    random.seed(23)
    macd_vals = [random.uniform(-0.05, 0.05) for _ in range(n)]
    diff_vals = [sum(macd_vals[:i + 1]) * 0.3 for i in range(n)]
    dea_vals = [d * 0.7 for d in diff_vals]

    all_vals = macd_vals + diff_vals + dea_vals
    v_min = min(all_vals) - 0.02
    v_max = max(all_vals) + 0.02
    zero_y = chart_y1 - (0 - v_min) / (v_max - v_min) * (chart_y1 - chart_y0 - 4 * SCALE)

    # 零轴
    d.line([(pad_h, zero_y), (W - pad_h, zero_y)], fill=GRAY_200, width=1)

    # MACD 柱
    for i, v in enumerate(macd_vals):
        bx = pad_h + bar_gap * (i + 0.15)
        vy = zero_y - v / (v_max - v_min) * (chart_y1 - chart_y0 - 4 * SCALE)
        color = UP_RED if v >= 0 else DOWN_GREEN
        top = min(zero_y, vy)
        bot = max(zero_y, vy)
        d.rectangle([bx, top, bx + bar_w, bot], fill=color)

    # DIFF / DEA 线
    def to_y(v):
        return zero_y - v / (v_max - v_min) * (chart_y1 - chart_y0 - 4 * SCALE)

    diff_pts = [(pad_h + bar_gap * (i + 0.5), to_y(v))
                for i, v in enumerate(diff_vals)]
    dea_pts = [(pad_h + bar_gap * (i + 0.5), to_y(v))
               for i, v in enumerate(dea_vals)]
    for pts in [diff_pts, dea_pts]:
        for i in range(len(pts) - 1):
            d.line([pts[i], pts[i + 1]], fill=(180, 100, 100) if pts is diff_pts else (100, 130, 180),
                   width=1)

    return y + h


# ----------------------------------------------------------------------------
# 交易按钮
# ----------------------------------------------------------------------------
def draw_trade_buttons(d, y):
    h = 40 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y, color=BORDER, width=1)
    draw_hline(d, y + h, color=BORDER, width=1)

    pad_h = 6 * SCALE
    pad_v = 4 * SCALE

    btn_y = y + pad_v
    btn_h = h - pad_v * 2
    # 5 个按钮 + 进度条
    progress_w = 56 * SCALE
    avail = W - pad_h * 2
    btn_w = (avail - progress_w - 4 * SCALE) / 5

    buttons = [("换股", SURFACE, FG_MEDIUM, BORDER),
               ("条件单", SURFACE, FG_MEDIUM, BORDER),
               ("买入", UP_RED, (255, 255, 255), None),
               ("卖出", DOWN_GREEN, (255, 255, 255), None)]

    bx = pad_h
    for label, bg, fg, bd in buttons:
        draw_trade_button(d, bx, btn_y, btn_w, btn_h, label, bg, fg, bd)
        bx += btn_w + 1 * SCALE

    # 进度
    px = bx + 1 * SCALE
    rounded_rect(d, [px, btn_y, px + progress_w, btn_y + btn_h],
                 radius=6, fill=GRAY_100, outline=BORDER, width=1)
    ptx = px + progress_w // 2
    pty = vcenter(btn_y, btn_h, text_h(d, "106天", F_NAV_BOLD))
    d.text((ptx - text_w(d, "106天", F_NAV_BOLD) // 2, pty),
           "106天", fill=ACCENT, font=F_NAV_BOLD)

    # 下一步按钮
    nx = px + progress_w + 1 * SCALE
    nw = W - pad_h - nx
    draw_trade_button(d, nx, btn_y, nw, btn_h, "下一步", ACCENT, (255, 255, 255), None)

    return y + h


def draw_trade_button(d, x, y, w, h, label, bg, fg, border):
    if border:
        rounded_rect(d, [x, y, x + w, y + h], radius=6, fill=bg, outline=border, width=1)
    else:
        rounded_rect(d, [x, y, x + w, y + h], radius=6, fill=bg)
    ty = vcenter(y, h, text_h(d, label, F_TRADE))
    d.text((x + (w - text_w(d, label, F_TRADE)) // 2, ty),
           label, fill=fg, font=F_TRADE)


# ----------------------------------------------------------------------------
# 资产信息表
# ----------------------------------------------------------------------------
def draw_asset_info(d, y):
    h = 56 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y, color=BORDER, width=1)

    pad_h = 6 * SCALE
    col_w = (W - pad_h * 2) / 6

    headers = ["市值", "盈亏", "持仓/可用", "成本/现价", "总资产/可用", "总盈亏"]

    # Row 1: 表头
    ry = y + 5 * SCALE
    for i, h_ in enumerate(headers):
        cx = pad_h + col_w * (i + 0.5)
        hw = text_w(d, h_, F_HEADER)
        d.text((cx - hw / 2, ry), h_, fill=FG_MEDIUM, font=F_HEADER)

    # Row 2: 主数据
    ry = y + 24 * SCALE
    r2_data = [("35722", FG_STRONG),
               ("410", UP_RED),
               ("5300", FG_STRONG),
               ("6.663", FG_STRONG),
               ("54008", FG_STRONG),
               ("4008", UP_RED)]
    for i, (v, c) in enumerate(r2_data):
        cx = pad_h + col_w * (i + 0.5)
        vw = text_w(d, v, F_ASSET_PRIMARY)
        d.text((cx - vw / 2, ry), v, fill=c, font=F_ASSET_PRIMARY)

    # Row 3: 副数据
    ry = y + 42 * SCALE
    r3_data = [("--", FG_STRONG),
               ("1.16%", UP_RED),
               ("5300", FG_STRONG),
               ("6.740", FG_STRONG),
               ("18286", FG_STRONG),
               ("+8.02%", UP_RED)]
    for i, (v, c) in enumerate(r3_data):
        cx = pad_h + col_w * (i + 0.5)
        vw = text_w(d, v, F_ASSET_SECONDARY)
        d.text((cx - vw / 2, ry), v, fill=c, font=F_ASSET_SECONDARY)

    return y + h


# ----------------------------------------------------------------------------
# 底部导航
# ----------------------------------------------------------------------------
def draw_bottom_nav(d, y):
    h = 83 * SCALE
    d.rectangle([0, y, W, y + h], fill=SURFACE)
    draw_hline(d, y, color=BORDER, width=1)

    # 5 个 tab
    tabs = [("home", "首页", False),
            ("training", "训练", True),  # 当前选中
            ("records", "记录", False),
            ("arena", "竞技", False),
            ("market", "行情", False),
            ("mine", "我的", False)]
    tab_w = W / len(tabs)
    cy = y + 14 * SCALE

    for i, (icon, label, active) in enumerate(tabs):
        tx = tab_w * (i + 0.5)
        # 图标
        draw_nav_icon(d, tx, cy, icon, active)
        # 标签
        f = F_NAV_BOLD if active else F_NAV
        col = ACCENT if active else FG_MUTED
        tw = text_w(d, label, f)
        ly = cy + 22 * SCALE
        d.text((tx - tw / 2, ly), label, fill=col, font=f)

    # Home indicator
    hi_w = 134 * SCALE
    hi_h = 5 * SCALE
    hi_x = (W - hi_w) // 2
    hi_y = y + h - 9 * SCALE
    rounded_rect(d, [hi_x, hi_y, hi_x + hi_w, hi_y + hi_h],
                 radius=3, fill=FG_STRONG)


def draw_nav_icon(d, cx, cy, icon, active):
    color = ACCENT if active else FG_MUTED
    s = 22 * SCALE
    if icon == "home":
        # 屋顶
        d.polygon([(cx - s / 2, cy + 2 * SCALE),
                   (cx, cy - s / 2),
                   (cx + s / 2, cy + 2 * SCALE)], outline=color, width=2)
        d.rectangle([cx - s / 3, cy + 2 * SCALE, cx + s / 3, cy + s / 2 + 1 * SCALE],
                    outline=color, width=2)
    elif icon == "training":
        # 三个圆点
        for dx in [-s / 3, 0, s / 3]:
            d.ellipse([cx + dx - 3 * SCALE, cy + 2 * SCALE,
                       cx + dx + 3 * SCALE, cy + 8 * SCALE], outline=color, width=2)
    elif icon == "records":
        # 三条横线
        for i in range(3):
            d.line([(cx - s / 2 + 2 * SCALE, cy + 3 * SCALE + i * 5 * SCALE),
                    (cx + s / 2 - 2 * SCALE, cy + 3 * SCALE + i * 5 * SCALE)],
                   fill=color, width=2)
    elif icon == "arena":
        # 奖杯
        d.arc([cx - s / 2 + 2 * SCALE, cy - 2 * SCALE, cx + s / 2 - 2 * SCALE, cy + s / 2],
              start=0, end=180, fill=color, width=2)
        d.line([(cx - 3 * SCALE, cy + s / 2 - 2 * SCALE),
                (cx - 3 * SCALE, cy + s / 2 + 2 * SCALE)], fill=color, width=2)
        d.line([(cx + 3 * SCALE, cy + s / 2 - 2 * SCALE),
                (cx + 3 * SCALE, cy + s / 2 + 2 * SCALE)], fill=color, width=2)
        d.rectangle([cx - 6 * SCALE, cy + s / 2 + 2 * SCALE, cx + 6 * SCALE, cy + s / 2 + 6 * SCALE],
                    fill=color)
    elif icon == "market":
        # K 线
        for i, h in enumerate([8, 5, 12, 7]):
            bx = cx - 8 * SCALE + i * 5 * SCALE
            c = UP_RED if i % 2 == 0 else DOWN_GREEN
            d.line([(bx, cy - 2 * SCALE), (bx, cy + 14 * SCALE - h * SCALE)], fill=c, width=2)
            d.rectangle([bx - 1.5 * SCALE, cy + 14 * SCALE - h * SCALE - 4 * SCALE,
                         bx + 1.5 * SCALE, cy + 14 * SCALE - h * SCALE],
                        fill=c)
    elif icon == "mine":
        # 人
        d.ellipse([cx - 5 * SCALE, cy - 2 * SCALE, cx + 5 * SCALE, cy + 8 * SCALE],
                  outline=color, width=2)
        d.arc([cx - 9 * SCALE, cy + 6 * SCALE, cx + 9 * SCALE, cy + 22 * SCALE],
              start=200, end=340, fill=color, width=2)


# ============================================================================
# 主入口
# ============================================================================
if __name__ == "__main__":
    render()
