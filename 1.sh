#!/bin/bash

# rosmon 调试脚本 - 用于排查段错误问题

echo "=== rosmon 调试信息 ==="
echo "时间: $(date)"
echo "用户: $(whoami)"
echo "ROS版本: $ROS_DISTRO"
echo "系统: $(uname -a)"
echo

# 检查 rosmon 安装
echo "=== 检查 rosmon 安装 ==="
if command -v rosrun >/dev/null 2>&1; then
    echo "✓ rosrun 可用"
else
    echo "✗ rosrun 不可用"
    exit 1
fi

if rospack find rosmon_core >/dev/null 2>&1; then
    echo "✓ rosmon_core 包已安装"
    echo "路径: $(rospack find rosmon_core)"
else
    echo "✗ rosmon_core 包未找到"
    exit 1
fi

# 检查可执行文件
ROSMON_EXEC=$(rospack find rosmon_core)/bin/rosmon
if [ -f "$ROSMON_EXEC" ]; then
    echo "✓ rosmon 可执行文件存在: $ROSMON_EXEC"
    echo "权限: $(ls -l $ROSMON_EXEC)"
else
    echo "✗ rosmon 可执行文件不存在"
fi

echo

# 检查核心转储设置
echo "=== 核心转储设置 ==="
echo "ulimit -c: $(ulimit -c)"
echo "核心转储模式: $(cat /proc/sys/kernel/core_pattern 2>/dev/null || echo '无法读取')"
echo

# 尝试简单的 rosmon 测试
echo "=== 测试 rosmon 基本功能 ==="
echo "尝试运行 rosmon --help..."

# 设置信号陷阱来捕获段错误
trap 'echo "检测到段错误!"; exit 139' SEGV

# 测试基本帮助命令
timeout 10s rosrun rosmon_core rosmon --help 2>&1 || {
    exit_code=$?
    case $exit_code in
        139) echo "✗ rosmon --help 发生段错误" ;;
        124) echo "✗ rosmon --help 超时" ;;
        *) echo "✗ rosmon --help 失败，退出码: $exit_code" ;;
    esac
    exit $exit_code
}

echo "✓ rosmon --help 成功"
echo

# 检查依赖库
echo "=== 检查依赖库 ==="
if command -v ldd >/dev/null 2>&1; then
    echo "rosmon 链接的库:"
    ldd "$ROSMON_EXEC" 2>/dev/null | head -10 || echo "无法检查库依赖"
else
    echo "ldd 命令不可用，跳过库检查"
fi

echo

# 检查 ROS 环境
echo "=== ROS 环境检查 ==="
echo "ROS_MASTER_URI: ${ROS_MASTER_URI:-未设置}"
echo "ROS_PACKAGE_PATH: ${ROS_PACKAGE_PATH:-未设置}"
echo "PYTHONPATH: ${PYTHONPATH:-未设置}"

# 检查 roscore 是否运行
echo
echo "检查 roscore 状态..."
if timeout 3s rostopic list >/dev/null 2>&1; then
    echo "✓ ROS master 可访问"
else
    echo "! ROS master 不可访问（这对测试 rosmon --help 不是必需的）"
fi

echo
echo "=== 测试完成 ==="
echo "如果此脚本成功运行，说明 rosmon 基本功能正常"
echo "如果在脚本监控器中仍然崩溃，问题可能在于 PTY 或环境变量设置"
