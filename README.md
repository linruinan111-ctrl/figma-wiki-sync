# Figma 原型同步到部门 Wiki

把这个仓库发给 Codex，即可在 Windows 上配置 Figma 和部门 Confluence Data Center。配置完成后，把需求对应的 Figma 文件或 Page 链接发给 Codex，它会读取需求原文、导出关键截图，并通过 Wiki API 发布。原型链接保留为「需求链接」。

## 第一次使用

这个仓库是私有的。请用有仓库访问权限的 GitHub 账号打开，或接收维护者发来的完整 Skill 文件夹。复制下面这段发给 Codex，把括号内换成自己的链接。

> 请安装或升级 https://github.com/linruinan111-ctrl/figma-wiki-sync 里的 figma-wiki-sync Skill，并帮我首次配置。部门 Wiki 的「产品需求文档」父页是（Wiki 链接），用（Figma 文件链接）验证我的 Figma 读取权限。先只验证连接。

1. **安装 Skill。** Codex 能读仓库时，从根目录安装整个 Skill。也可以在 GitHub 下载 ZIP，再把解压的目录交给 Codex。在新版 Codex 中，手动安装可把整个文件夹放在用户目录的 `~/.agents/skills/figma-wiki-sync`。已有安装升级时保留 `config.local.json`。开启新会话后，输入 `$figma-wiki-sync` 验证发现情况。 [Codex Skill 安装说明](https://developers.openai.com/api/reference/cli)
2. **连接 Figma。** 在 Codex 的插件中连接 Figma，登录能打开目标文件的账号。插件已连接时直接验证文件权限。连接后的 Codex 会显示实际读到的 Page；如果公司 Figma 要求审批，请先在 Figma 完成授权。
3. **连接 Wiki。** 保持公司内网或 VPN 可用。PAT 是 Confluence 发给你个人的 API 钥匙，调用时沿用你的 Wiki 权限。在 Wiki 头像菜单打开设置，进入「个人访问令牌」，创建一个 PAT。按照 Codex 打开的本机 PowerShell 隐藏提示输入。脚本先读 Wiki 验证，再把 PAT 存入当前 Windows 用户的凭据管理器。后续发布自动读取；换电脑、换 Windows 用户或 PAT 到期时再配置。 [Confluence 个人访问令牌说明](https://confluence.atlassian.com/enterprise/using-personal-access-tokens-1026032365.html)
4. **确认目录。** Codex 可通过你给的产品需求文档父页读取空间和直属子页，匹配自选、个股、行情、交易、星投等目录，并把匹配结果保存到本机配置。首次验证只读取 Wiki。正式发布还需要对应页面的创建、编辑和上传附件权限。

## 日常使用

- `$figma-wiki-sync` 把（Figma 链接）里 V5.22 的自选需求同步到 Wiki。保留原文、关键截图和对应 UX 说明。
- `$figma-wiki-sync` 只发布「涨停分析推送」到行情页，这次只挂需求链接。
- `$figma-wiki-sync` 检查（Figma 链接）对应的 Wiki 目录、待发布项和冲突，先预演。

默认按 Figma Page 创建 Wiki 子页，或者给已有且匹配的纯链接页补上内容。正文沿用需求原文，设计示例保留截图，UX 原文放在对应图旁。现有正文与此次内容不同时会列为待核对。源内容、目录或图文对应不明确时跳过并说明。发布结束后返回核验结果和 Wiki 链接。

## 手动执行

在 Skill 根目录将 [config.example.json](config.example.json) 复制为 `config.local.json`，填写 Wiki 的 HTTPS 基址。自动发现模式可先将 `spaceKey` 留空、`folders` 设为 `{}`，然后把下方示例 ID 换成 Wiki URL 中的 `pageId`。脚本会输出实际空间和直属子页，将核对后的分类与 ID 填回配置。配置已有目录时可直接使用连接检查。

```powershell
# 从提供的父页读取 Wiki 空间和子页，同时安全保存 PAT
& ./scripts/Sync-Wiki.ps1 -DiscoverFromPageId '100000' -StorePersonalAccessToken

# 校验本机配置中的空间和父页。复用已存 PAT
& ./scripts/Sync-Wiki.ps1 -CheckConnection

# 发布预演和正式发布
& ./scripts/Sync-Wiki.ps1 -ManifestPath 'C:/work/figma-release.json'
& ./scripts/Sync-Wiki.ps1 -ManifestPath 'C:/work/figma-release.json' -Publish
```

令牌到期时运行 `-CheckConnection -StorePersonalAccessToken`。脚本使用默认的本机配置，可用 `-ConfigPath` 覆盖。Windows 凭据部署使用 Windows PowerShell，不依赖 Python 或 Node.js。

[发布清单示例](manifest.example.json) 包含纯链接与正文。每个 section 可有 `heading`、`paragraphs`，或 `image` 加 `paragraphs`。其中 `image` 是清单目录下的 PNG/JPEG 相对路径，`paragraphs` 里的 UX 说明会出现在图下。清单默认旁边生成 `.wiki-results.csv`。需要明确替换本工具已发布的整个同步段时，用预演的 `WikiVersion` 填该 Page 的 `expectedVersion`，核对现有正文后加 `-ReplaceManagedContent` 和 `-Publish`。Wiki 版本变化时脚本会拒绝覆盖。

真正的 Wiki 配置、PAT、Figma 清单和截图留在本机。下载仓库本身不会授予公司 Figma 或 Wiki 权限。云端 Confluence 和 macOS 的凭据存储不在当前脚本的支持范围内。
