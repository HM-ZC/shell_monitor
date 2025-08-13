#!/bin/bash
CONTAINER_NAME="naughty_mahavira"
PYTHON_SCRIPT="/root/1.py"
ROS_VERSION="noetic"
WORKSPACE_PATH="/root/orb_ws"
FASTLIO_WS_PATH="/root/fastlio_ws"

cleanup() {
    echo "执行清理操作..."
    docker stop $CONTAINER_NAME >/dev/null 2>&1 && echo "Docker容器已停止"
    pkill -f "roscore" >/dev/null 2>&1
}
trap cleanup EXIT SIGINT SIGTERM

echo "配置X11访问..."
xhost +local:  

echo "启动Docker容器: $CONTAINER_NAME..."
if ! docker start $CONTAINER_NAME; then
    echo "错误：容器启动失败！可能原因："
    echo "  1. 容器不存在（需用 docker run 创建）"
    echo "  2. 容器已处于运行状态（使用 docker ps 查看）"
    exit 2
fi

echo "启动ROS服务..."
docker exec -i $CONTAINER_NAME bash -c "
    source /opt/ros/$ROS_VERSION/setup.bash || exit 10
    cd $WORKSPACE_PATH || { echo '错误：工作空间不存在'; exit 11; }
    source ./devel/setup.bash || { echo '错误：工作空间编译异常'; exit 12; }

    roscore > /dev/null 2>&1 &
    ROSCORE_PID=\$!
    echo \${ROSCORE_PID} > /tmp/roscore.pid

    echo '等待ROS核心启动...'
    for i in {1..10}; do
        if rosnode list 2>/dev/null | grep -q '/rosout'; then
            echo 'ROS核心已就绪'
            break
        fi
        sleep 1
        [ \$i -eq 10 ] && { echo '错误：roscore启动超时'; exit 13; }
    done

    { cd $FASTLIO_WS_PATH && source ./devel/setup.bash; } || { echo '警告：第二工作空间加载失败'; }
    echo '启动Python脚本...'
    python3 -u $PYTHON_SCRIPT &&\
    PYTHON_PID=\$!
    echo \${PYTHON_PID} > /tmp/python.pid
    wait \$PYTHON_PID
    echo 'Python脚本已退出'
" || {
    status_code=$?
    echo "错误：容器内操作失败（错误码 $status_code）"
    exit $((status_code + 20))
}

echo "所有服务已正常启动"
