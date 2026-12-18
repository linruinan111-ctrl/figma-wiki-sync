---
name: figma-wiki-sync
description: Connect a colleague’s Figma account and Confluence Data Center Wiki, then publish or check Figma requirements as versioned Wiki child pages with original text, screenshots, and source links. Use for 接入部门 Wiki, 同步 Figma 原型, 补录需求正文, or checking a release.
---

# Figma → 部门 Wiki

## 首次接入

- 按 [README](README.md) 安装与接入。发现 Figma 插件已连接时，直接读取用户给出的文件。缺少插件时使用可用的插件发现和授权流程，用户在 Figma 界面登录并授权。先读目标文件的 Page 列表验证权限，即使认证成功也要实际验证文件可以读取。工具支持时建立读取会话。
- 读取本机配置和 Windows 凭据。缺配置时，从用户提供的部门 Wiki「产品需求文档」父页 URL 提取 HTTPS 基址和 pageId。用 -DiscoverFromPageId 查询空间和直属子页，按 Wiki 实际标题与用户要求配置目录。若需令牌，引导用户在 Wiki 创建个人 PAT，并安排本机可交互 PowerShell 的隐藏输入提示。令牌只经过本机凭据管理器。
- 运行 -CheckConnection 核对空间和配置中的父页。这个检查与发布清单独立，验证的是读取权限。HTTP 401 核对用户和令牌有效期，403 核对 Wiki 权限，超时先排查内网连接。

## 发布与回读

1. 从 Figma 枚举指定文件的直接 Page，记录真实 Page ID、标题和版本。按已验证的分类映射匹配父页。区分同名副本、旧版、分隔页和需求页。需要同步到多个目录时，按用户授权逐个确定目标和标题，遇到空间内同名冲突时先报告。
2. 按 [清单示例](manifest.example.json) 生成本地清单。用 sections 按阅读顺序保留需求原文，包括条件、例外、字段、交互和产品文案。界面示例使用关键截图。把对应 UX 标注写在同一截图 section 的 paragraphs 里，优先读取 Figma 的原生文字层。截图从 Figma 导出到清单旁的任务目录。只有截图中的示例行情、股票名或普通界面标签留在图片里。源内容或图文对应不明的 Page 放到 skip，并在结果说明原因。用户明确只同步链接时可省略 sections。
3. 使用 [脚本](scripts/Sync-Wiki.ps1) 对清单做只读预演。只在用户要求发布时带 -Publish。脚本通过 Confluence REST 建页或在匹配的链接页补录，复读原链接、正文和渲染截图。普通发布遇到已有内容差异会报告冲突；需要替换本工具上次同步的整段正文时，先查看现有内容并保留其人工编辑，用预演得到的 WikiVersion 填 expectedVersion，并在用户已授权整段替换时加 -ReplaceManagedContent。其他已有页面先保留，遇到失败按预演和实际 readback 决定重试。
4. 汇报已核验的 Wiki 链接、已存在、跳过和待核验项。保留有效 PAT 供下次复用。真实配置、清单、图和报告放在本地任务工作区，GitHub 只存可复用脚本和示例。
