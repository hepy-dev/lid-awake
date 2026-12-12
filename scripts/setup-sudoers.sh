#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "请使用 sudo 运行此脚本："
  echo "  sudo '$0'"
  exit 1
fi

TARGET_USER="${SUDO_USER:-}"
if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" ]]; then
  echo "无法识别当前普通用户（SUDO_USER 为空），请使用普通用户配合 sudo 运行。"
  exit 1
fi

if ! id "$TARGET_USER" >/dev/null 2>&1; then
  echo "用户不存在：$TARGET_USER"
  exit 1
fi

SUDOERS_FILE="/etc/sudoers.d/lid-awake"
TMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE"' EXIT

cat > "$TMP_FILE" <<EOF
# Managed by LidAwake: allow toggling pmset disablesleep (0/1) without password
$TARGET_USER ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1
EOF

chmod 0440 "$TMP_FILE"

if ! /usr/sbin/visudo -cf "$TMP_FILE"; then
  echo "sudoers 语法校验失败，已中止写入。"
  exit 1
fi

/usr/bin/install -m 0440 -o root -g wheel "$TMP_FILE" "$SUDOERS_FILE"
echo "已安装精准免密规则：$SUDOERS_FILE"
echo "仅放行用户 $TARGET_USER 执行："
echo "  /usr/bin/pmset -a disablesleep 0"
echo "  /usr/bin/pmset -a disablesleep 1"
