#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "请使用 sudo 运行此脚本："
  echo "  sudo '$0'"
  exit 1
fi

SUDOERS_FILE="/etc/sudoers.d/lid-awake"
if [[ -f "$SUDOERS_FILE" ]]; then
  rm -f "$SUDOERS_FILE"
  echo "已移除免密规则：$SUDOERS_FILE"
else
  echo "未发现免密规则：$SUDOERS_FILE"
fi
