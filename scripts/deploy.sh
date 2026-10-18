#!/usr/bin/env bash
# 上线前的护栏：线上必须对应一个提交过的版本。
# 原先 wrangler 带 --commit-dirty=true，工作区有没提交的改动也照样发出去，
# 线上跑的代码在仓库里找不到出处，出了问题无从回溯。
set -euo pipefail

cd "$(dirname "$0")/.."

# 未跟踪文件也算：public/ 或 src/ 里漏提交的新文件同样会被打进产物。
# .claude/ 是本地工具配置，不进构建，放过。
dirty="$(git status --porcelain | grep -v ' \.claude/' || true)"
if [[ -n "$dirty" ]]; then
  echo "工作区有未提交的改动，先提交再部署：" >&2
  echo "$dirty" >&2
  exit 1
fi

npm test
npm run build
npx wrangler pages deploy dist --project-name=insect-world --branch=master
