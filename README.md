# Figma → Wiki 同步助手

把 Figma 上选中的设计、文案、流程图或评审材料写入 Confluence Data Center。可以在任意指定的 Wiki 父页下新建子页，也可以把一段内容追加到已有 Wiki 页。Codex 负责读源、导出截图、组织内容和确认落点，脚本通过 Wiki REST API 发布并回读。

## 转发给同事

把下面一段交给 Windows 上的 Codex，换成自己的两个链接。

> 请安装 https://github.com/linruinan111-ctrl/figma-wiki-sync 的 Skill，一步一步帮我连接我自己的工作 Figma 账号、创建我的 Wiki 个人访问令牌并配置本机连接。Figma 用（文件链接）验证，Wiki 用（公司 Wiki 页面链接）验证。然后先停在连接验证结果。

## 第一次使用

1. **安装 Skill。** 把仓库链接发给 Codex，由 Codex 下载和安装。也可以下载 ZIP 后把整个文件夹交给 Codex。手动安装时，可把目录放到用户级 `~/.agents/skills/figma-wiki-sync`。已有安装升级时保留本机的 `config.local.json`，随后新开会话并调用 `$figma-wiki-sync`。 [Codex Skill 安装说明](https://developers.openai.com/api/reference/cli)
2. **连接自己的 Figma。** Codex 会检查官方 Figma 插件。有连接就试读你提供的文件；需要授权时，它会带你打开连接入口，由你登录工作账号，完成 Figma 的 OAuth 或公司 SSO。看到 Codex 报出实际读取的文件或节点以后再继续。
3. **创建自己的 Wiki PAT。** PAT 是 Confluence 发给你的个人 API 钥匙，沿用你在 Wiki 的权限。Codex 会带你到 Wiki 的 **头像 → 设置 → 个人访问令牌 → 创建令牌**，可以用 “Codex Figma Wiki” 做名字。由你在 Wiki 确认创建和复制一次性令牌，然后直接粘到本机 PowerShell 的隐藏输入提示。令牌保存在当前 Windows 用户的凭据管理器，有效期内自动复用。 [Confluence PAT 文档](https://confluence.atlassian.com/enterprise/using-personal-access-tokens-1026032365.html)
4. **验证 Wiki API。** Codex 从你给的 Wiki 页面链接识别公司实例和空间，验证能读取目标页，并保存本机配置。首次设置只读取 Wiki。正式发布还需要目标页的创建或编辑权限，以及适用时的附件上传权限。换 Windows 用户或电脑时重复一次，令牌到期时只更新凭据。

## 日常怎么说

- `$figma-wiki-sync` 把这个 Frame（Figma 链接）里的交互说明和三个界面状态，作为子页发布到（Wiki 父页链接）。
- `$figma-wiki-sync` 把这块 FigJam 的流程图和结论追加到（已有 Wiki 页面链接），保留原页面正文。
- `$figma-wiki-sync` 把这个文件里经我选中的几个 Page 放到以下 Wiki 部分。先预览，列出找不到目录的项。

每次可以换文件、换 Wiki 目标、换发布方式。批量发版仍支持版本化标题和常用分类映射。成品通常包括「需求链接」、所选文字和关键图片，UX 说明可跟在对应图后。

## 手动运行

在 Skill 根目录运行。把示例换成实际 Wiki 的 HTTPS 页面直链，URL 需包含 `pageId`。使用短链或路径标题时，先在 Wiki 打开页面并取得标准页面链接。

```powershell
# 识别部门 Wiki，验证并保存 PAT 与本机配置
& ./scripts/Sync-Wiki.ps1 -WikiPageUrl 'https://wiki.example.com/pages/viewpage.action?pageId=100000' -StorePersonalAccessToken

# 验证已经保存的连接
& ./scripts/Sync-Wiki.ps1 -CheckConnection

# 对同一份清单预演、发布和回读
& ./scripts/Sync-Wiki.ps1 -ManifestPath 'C:/work/figma-sync.json'
& ./scripts/Sync-Wiki.ps1 -ManifestPath 'C:/work/figma-sync.json' -Publish
```

[清单示例](manifest.example.json) 同时展示向父页建子页、向已有 Wiki 页加入内容。需要批量发版时给清单增加 `version`，需要常用目录映射时按 [配置示例](config.example.json) 在本机增加 `folders`。每个 `sections` 条目可包含标题、原文段落以及一张相对路径的 PNG/JPEG。结果默认写到清单旁的 `.wiki-results.csv`。

本仓库只提供可复用代码和示例。公司 Wiki 地址、凭据、Figma 内容和实际发布资料保存在使用者的本机。个人令牌存储目前支持 Windows，Wiki API 面向 Confluence Data Center。
