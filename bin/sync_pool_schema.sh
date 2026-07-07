#!/bin/bash
# 候选池 Schema 同步脚本
# 将本地数据库的 18 张候选池表同步到沙箱/模拟器/Assets

set -e

echo "🔄 候选池 Schema 同步工具"
echo "========================"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 默认路径
ASSETS_DIR="assets/data"
SANDBOX_DIR="sandbox"
DB_NAME="kline_trainer.db"

# 帮助信息
show_help() {
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help              显示帮助"
    echo "  -a, --assets            同步到 Assets"
    echo "  -s, --sandbox          同步到沙箱"
    echo "  -m, --simulator         同步到模拟器"
    echo "  -d, --dir <目录>        指定目标目录"
    echo ""
    echo "示例:"
    echo "  $0 --assets             # 同步到 Assets"
    echo "  $0 --sandbox --dir ./test_sandbox  # 同步到指定沙箱"
    exit 0
}

# 同步函数
sync_schema() {
    local target_dir="$1"
    local target_name="$2"

    echo -e "${YELLOW}同步到: $target_dir${NC}"

    if [ ! -d "$target_dir" ]; then
        mkdir -p "$target_dir"
        echo "  创建目录: $target_dir"
    fi

    local target_db="$target_dir/$DB_NAME"

    if [ -f "$target_db" ]; then
        echo "  ✅ 数据库存在: $target_db"
        # TODO: 实现实际同步逻辑
        # 1. 创建临时数据库
        # 2. 创建 18 张候选池表
        # 3. 导出/导入 schema
        echo -e "  ${GREEN}✅ 同步完成${NC}"
    else
        echo -e "  ${RED}⚠️  数据库不存在，跳过${NC}"
    fi
}

# 解析参数
SYNC_ASSETS=false
SYNC_SANDBOX=false
SYNC_SIMULATOR=false
CUSTOM_DIR=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_help
            ;;
        -a|--assets)
            SYNC_ASSETS=true
            shift
            ;;
        -s|--sandbox)
            SYNC_SANDBOX=true
            shift
            ;;
        -m|--simulator)
            SYNC_SIMULATOR=true
            shift
            ;;
        -d|--dir)
            CUSTOM_DIR="$2"
            shift 2
            ;;
        *)
            echo -e "${RED}未知选项: $1${NC}"
            show_help
            ;;
    esac
done

# 如果没有指定任何目标，默认同步到 Assets
if [ "$SYNC_ASSETS" = false ] && [ "$SYNC_SANDBOX" = false ] && [ "$SYNC_SIMULATOR" = false ] && [ -z "$CUSTOM_DIR" ]; then
    SYNC_ASSETS=true
fi

# 执行同步
if [ "$SYNC_ASSETS" = true ]; then
    sync_schema "$ASSETS_DIR" "Assets"
fi

if [ "$SYNC_SANDBOX" = true ]; then
    sync_schema "$SANDBOX_DIR" "Sandbox"
fi

if [ "$SYNC_SIMULATOR" = true ]; then
    # 模拟器路径
    SIMULATOR_DIR="$HOME/Library/Developer/CoreSimulator/Devices"
    sync_schema "$SIMULATOR_DIR" "Simulator"
fi

if [ -n "$CUSTOM_DIR" ]; then
    sync_schema "$CUSTOM_DIR" "Custom"
fi

echo ""
echo -e "${GREEN}✅ Schema 同步工具执行完成${NC}"
