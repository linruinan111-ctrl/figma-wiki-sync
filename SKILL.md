---
name: figma-wiki-sync
description: Guide first-time Figma and Confluence Data Center setup in Codex, including personal account authorization and Windows PAT storage. Sync a Figma design, selected frames, FigJam board, slides, or release to chosen Wiki pages with text, images, and source links.
---

# Figma → Wiki

## 首次接入，逐步带同事操作

只收集两个入口链接：要验证读取权限的 Figma 文件，以及任意一个公司 Wiki 页面。用户完成一个需要本人操作的步骤后，继续验证并配置下一项。

1. **确认 Figma 账号。** 检查 Codex 是否有 Figma 工具和已连接的账号。没有插件时带用户打开 Codex 插件面板启用官方 Figma 插件。需要登录时打开授权入口，由本人选择能访问工作文件的 Figma 账号并完成 SSO 或 OAuth。若连接了多个账号，先按用户确认的工作账号读取目标链接，验证能读到文件或选中节点，再继续。现有正确连接直接复用。
2. **检查 Wiki 并创建个人 PAT。** 从用户提供的公司 Wiki 页面打开站点。先检查本机配置和凭据；已有有效 PAT 时复用。否则带用户前往 **头像 → 设置 → 个人访问令牌 → 创建令牌**。使用本人账号，命名可用 “Codex Figma Wiki”，有效期遵循公司设置。用户要求协助创建且浏览器支持时，可带到创建界面并填名称；在出现一次性令牌前将控制权交还给用户。由用户本人确认创建、复制令牌，并粘贴到本机 Windows PowerShell 的隐藏提示。令牌不进入聊天、剪贴板读取工具、截图、参数或文件。若菜单缺失，提示核对站点登录或 PAT 是否由管理员启用。
3. **配置并验证。** 用 [同步脚本](scripts/Sync-Wiki.ps1) 传入 -WikiPageUrl 和 -StorePersonalAccessToken，使用该 Wiki 页面自动验证 HTTPS 基址、空间和实际页面，然后保存本机配置和 Windows 凭据。通过已有凭据引导其他 Wiki 空间时省略令牌参数并用发现结果中的 SpaceKey。配置后用 -CheckConnection 验证已保存的连接。只验证读取权限，发布时再根据实际 API 结果判断编辑和附件权限。首次接入结束时给出 Figma 已读文件、Wiki 已读空间和本机是否成功保存。

## 已接入，按目的地发布

- 给定 **Figma 内容 + Wiki 目标 + 动作**。支持 Figma Page、Frame、选中的节点或可由连接器读取的 FigJam 和 Slides。用户要摘出文案或几个状态就只读取所选范围。建立 Figma 读取会话（如工具支持），用真实文件 key、节点 ID 和原始文字，允许按用户要求整理、节选或保留原文。图示使用导出图，同组 UX 说明紧贴图下。
- 在 [清单](manifest.example.json) 里设置单文件的 fileKey，非设计文件设置 sourceType（design、board、slides 或 proto）。不同 Figma 文件分别建清单。按用户选择，在任意父页下新建用 parentId，追加到已有 Wiki 页用 wikiPageId。不同空间用对应的 spaceKey。所有目标 ID 来自本机 Wiki 配置或实际 API 查验，禁止猜测。只有批量发版需要 version 和长期 folder 路由。
- sections 按显示顺序写入，可含 heading、paragraphs、image（PNG/JPEG，清单目录下的相对路径）。需要图旁说明时让 image 和该说明处在同一 section。清单与图片放在本机任务目录。内容、权限或落点不明则跳过并说明。
- 先不带 -Publish 核对目标和冲突。用户要求发布后带 -Publish，复读页面、版本和截图。追加已有页面保留原正文；同内容的安全重试不会重复写入，遇到已有内容差异先核对。已同步子页没有可靠的同步段落结束边界；即使指定 -ReplaceManagedContent 且 expectedVersion 匹配，也不得自动覆盖有差异的内容。请人工确认并只编辑同步段落，或在用户同意后发布到新子页。
- 最终给出 Wiki 链接、已核验结果和失败或跳过原因。PAT 继续保留在当前 Windows 用户的凭据管理器。
