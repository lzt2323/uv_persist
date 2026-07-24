#!/usr/bin/env bash
set -euo pipefail

# 用法：
#   ./setup_uv_persist.sh /你的挂载目录/uv_persist
#
# 例如：
#   ./setup_uv_persist.sh /mnt/data/lzt/uv_persist
#
# 如果不传参数，默认使用本脚本所在的 uv_persist 目录

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

if [ "$#" -gt 0 ]; then
  UV_ROOT_INPUT="$1"
else
  UV_ROOT_INPUT="$SCRIPT_DIR"
fi

mkdir -p "$UV_ROOT_INPUT"
UV_ROOT="$(cd -- "$UV_ROOT_INPUT" && pwd -P)"

UV_BIN_DIR="$UV_ROOT/bin"
UV_CACHE_ROOT="$UV_ROOT/cache"
UV_CACHE_DIR_PATH="$UV_CACHE_ROOT/uv"
UV_DATA_HOME="$UV_ROOT/data"
UV_CONFIG_HOME="$UV_ROOT/config"
UV_CREDENTIALS_PATH="$UV_ROOT/credentials"
UV_TOOL_DIR_PATH="$UV_ROOT/tools"
UV_TOOL_BIN_DIR_PATH="$UV_ROOT/tool-bin"
UV_PYTHON_DIR="$UV_ROOT/pythons"
UV_PYTHON_BIN_DIR_PATH="$UV_ROOT/python-bin"
UV_NETRC_FILE="$UV_ROOT/.netrc"
UV_ENV_FILE="$UV_ROOT/uv_env.sh"
XDG_CACHE_HOME_PATH="$UV_CACHE_ROOT/xdg"
PIP_CACHE_DIR_PATH="$UV_CACHE_ROOT/pip"
HF_HOME_PATH="$UV_DATA_HOME/huggingface"
HF_HUB_CACHE_PATH="$UV_CACHE_ROOT/huggingface/hub"
TRANSFORMERS_CACHE_PATH="$UV_CACHE_ROOT/huggingface/transformers"
TORCH_HOME_PATH="$UV_CACHE_ROOT/torch"
WANDB_DIR_PATH="$UV_DATA_HOME/wandb"
WANDB_CACHE_DIR_PATH="$UV_CACHE_ROOT/wandb"
MPLCONFIGDIR_PATH="$UV_CONFIG_HOME/matplotlib"

echo "[1/6] 创建 uv 持久化目录..."
mkdir -p \
  "$UV_BIN_DIR" \
  "$UV_CACHE_ROOT" \
  "$UV_CACHE_DIR_PATH" \
  "$XDG_CACHE_HOME_PATH" \
  "$PIP_CACHE_DIR_PATH" \
  "$HF_HOME_PATH" \
  "$HF_HUB_CACHE_PATH" \
  "$TRANSFORMERS_CACHE_PATH" \
  "$TORCH_HOME_PATH" \
  "$WANDB_DIR_PATH" \
  "$WANDB_CACHE_DIR_PATH" \
  "$MPLCONFIGDIR_PATH" \
  "$UV_DATA_HOME" \
  "$UV_CONFIG_HOME" \
  "$UV_CREDENTIALS_PATH" \
  "$UV_TOOL_DIR_PATH" \
  "$UV_TOOL_BIN_DIR_PATH" \
  "$UV_PYTHON_DIR" \
  "$UV_PYTHON_BIN_DIR_PATH"

touch "$UV_NETRC_FILE"

chmod 700 "$UV_ROOT" || true
chmod 700 "$UV_CREDENTIALS_PATH" || true
chmod 600 "$UV_NETRC_FILE" || true

echo "[2/6] 生成 uv 环境变量文件：$UV_ENV_FILE"

cat > "$UV_ENV_FILE" <<EOF
# uv persistent environment
# 进入新容器后执行：
#   source $UV_ENV_FILE

export UV_ROOT="$UV_ROOT"

# uv / uvx 可执行文件安装目录
export UV_INSTALL_DIR="$UV_BIN_DIR"

# uv 缓存目录，依赖包下载缓存会放这里
export UV_CACHE_DIR="$UV_CACHE_DIR_PATH"

# 用户级数据目录 / 配置目录 / 缓存目录，都固定到持久化根目录
export XDG_DATA_HOME="$UV_DATA_HOME"
export XDG_CONFIG_HOME="$UV_CONFIG_HOME"
export XDG_CACHE_HOME="$XDG_CACHE_HOME_PATH"

# 常见 Python/ML 工具缓存目录，避免写入容器默认 HOME
export PIP_CACHE_DIR="$PIP_CACHE_DIR_PATH"
export HF_HOME="$HF_HOME_PATH"
export HF_HUB_CACHE="$HF_HUB_CACHE_PATH"
export TRANSFORMERS_CACHE="$TRANSFORMERS_CACHE_PATH"
export TORCH_HOME="$TORCH_HOME_PATH"
export WANDB_DIR="$WANDB_DIR_PATH"
export WANDB_CACHE_DIR="$WANDB_CACHE_DIR_PATH"
export MPLCONFIGDIR="$MPLCONFIGDIR_PATH"

# uv auth 的凭据目录
export UV_CREDENTIALS_DIR="$UV_CREDENTIALS_PATH"

# uv tool install 安装的工具目录
export UV_TOOL_DIR="$UV_TOOL_DIR_PATH"
export UV_TOOL_BIN_DIR="$UV_TOOL_BIN_DIR_PATH"

# uv 管理的 Python 安装目录
export UV_PYTHON_INSTALL_DIR="$UV_PYTHON_DIR"
export UV_PYTHON_BIN_DIR="$UV_PYTHON_BIN_DIR_PATH"

# netrc 认证文件，可用于私有源
export NETRC="$UV_NETRC_FILE"

# 挂载目录有时候跨文件系统，copy 更稳；如果你追求速度，可以注释掉这一行
export UV_LINK_MODE="copy"

export PATH="$UV_BIN_DIR:$UV_TOOL_BIN_DIR_PATH:$UV_PYTHON_BIN_DIR_PATH:\$PATH"
EOF

chmod 600 "$UV_ENV_FILE"

echo "[3/6] 当前 shell 加载环境变量..."
# shellcheck disable=SC1090
source "$UV_ENV_FILE"

echo "[4/6] 检查 uv 是否已经安装..."

if [ -x "$UV_BIN_DIR/uv" ]; then
  echo "已找到 uv：$UV_BIN_DIR/uv"
else
  echo "未找到 uv，开始安装到挂载目录：$UV_BIN_DIR"

  if command -v curl >/dev/null 2>&1; then
    curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="$UV_BIN_DIR" sh
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="$UV_BIN_DIR" sh
  else
    echo "错误：容器里没有 curl 或 wget，无法下载安装 uv。"
    echo "请先安装 curl 或 wget。"
    exit 1
  fi
fi

echo "[5/6] 检查 uv 版本和目录..."
export PATH="$UV_BIN_DIR:$UV_TOOL_BIN_DIR_PATH:$UV_PYTHON_BIN_DIR_PATH:$PATH"

uv --version
echo
echo "uv 路径："
which uv
echo
echo "uv 缓存目录："
uv cache dir || true
echo
echo "uv 凭据目录："
uv auth dir || true

echo "[6/6] 尝试写入 ~/.bashrc，方便当前容器自动加载..."
BASHRC="$HOME/.bashrc"

if [ -f "$BASHRC" ]; then
  if ! grep -Fq "$UV_ENV_FILE" "$BASHRC"; then
    echo "" >> "$BASHRC"
    echo "# uv persistent environment" >> "$BASHRC"
    echo "source $UV_ENV_FILE" >> "$BASHRC"
    echo "已写入：$BASHRC"
  else
    echo "$BASHRC 里已经存在 uv 环境配置，跳过。"
  fi
else
  echo "没有找到 $BASHRC，跳过自动写入。"
fi

echo
echo "完成。"
echo
echo "以后进入新容器后执行："
echo "  source $UV_ENV_FILE"
echo
echo "测试："
echo "  uv --version"
echo "  uv python list"
echo "  uv cache dir"
echo
echo "如果你要登录私有 Python 源，例如公司 PyPI："
echo "  uv auth login your.package.host.com"
echo
echo "注意：$UV_ROOT 里面可能包含认证信息，不要提交到 Git，不要发给别人。"
