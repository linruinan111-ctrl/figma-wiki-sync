# Figma Wiki Sync

面向 Codex 的 Figma → Confluence Data Center 同步工具。它读取指定的设计内容，将正文、关键截图和 Figma 源链接写入 Wiki。可创建子页，也可把内容追加到已有页面。

## 环境与权限

| 组件 | 要求 |
| --- | --- |
| Codex | 可安装用户级 Skill，并启用官方 Figma 插件 |
| Figma | 当前连接的账号可读取目标文件或选中节点 |
| Confluence | Data Center 实例启用个人访问令牌（PAT），本机可访问该实例 |
| 运行环境 | Windows PowerShell。PAT 存储使用 Windows 凭据管理器 |
| 发布权限 | 目标位置允许创建或编辑页面。发布截图时还需要上传附件权限 |

## 安装

从 GitHub 克隆仓库，或下载 ZIP 并解压。将仓库根目录安装为用户级 Skill，例如放在 `~/.agents/skills/figma-wiki-sync`，确认 `SKILL.md` 直接位于该目录中。升级时保留本机的 `config.local.json`。开启新的 Codex 会话，调用 `$figma-wiki-sync`。 [Codex Skill 安装文档](https://developers.openai.com/api/reference/cli)

## 首次配置

1. **连接 Figma。** 在 Codex 中启用 Figma 插件，使用有目标文件访问权限的账号完成授权。用一个实际的 Figma 文件或节点链接验证读取权限。
2. **创建 Wiki PAT。** 在 Confluence 中依次打开 **头像 → 设置 → 个人访问令牌 → 创建令牌**。PAT 继承当前账号的 Wiki 权限。创建后将令牌粘贴到本机 PowerShell 的隐藏输入提示。 [Atlassian PAT 文档](https://confluence.atlassian.com/enterprise/using-personal-access-tokens-1026032365.html)
3. **验证连接。** 向 Skill 提供一个带 `pageId` 的 Wiki 页面链接。脚本从链接识别实例，读取目标页与空间，验证成功后保存本机配置和凭据。首次配置只读，不会创建 Wiki 页面。

也可在 Skill 根目录直接运行：

```powershell
& ./scripts/Sync-Wiki.ps1 -WikiPageUrl 'https://wiki.example.com/pages/viewpage.action?pageId=100000' -StorePersonalAccessToken
& ./scripts/Sync-Wiki.ps1 -CheckConnection
```

后续运行会复用当前 Windows 用户的 PAT。令牌到期时，创建新令牌并以 `-CheckConnection -StorePersonalAccessToken` 更新本机凭据。Wiki 地址和目录映射保存在 `config.local.json`，令牌保存在凭据管理器。

## 同步内容

在 Codex 调用 `$figma-wiki-sync`，指定 Figma 来源、Wiki 目标和写入方式。来源可以是设计 Page、Frame 或选中节点，也可以是连接器可读取的 FigJam 或 Slides。

| 写入方式 | 目标 | 行为 |
| --- | --- | --- |
| 创建子页 | Wiki 父页面 | 在指定父页下创建页面，写入 Figma 链接和所选内容 |
| 追加正文 | 已有 Wiki 页面 | 在原正文之后加入同步内容，保留现有页面 |
| 批量发版 | 已配置的分类目录 | 按版本和分类匹配子页，报告冲突及未匹配项 |

正文保留可核对的需求文字。界面样例使用截图，可将 UX 说明放在对应截图下方。已有同步内容发生差异时，脚本会报告冲突。同一份内容重复执行时会先检查目标页。

### 手动预演和发布

每份清单对应一个 Figma 文件。按照 [清单示例](manifest.example.json) 填写 `fileKey` 和节点 ID。新建时指定 `parentId`，追加时指定 `wikiPageId`。可以用 `spaceKey` 选择目标空间。批量发版可按 [配置示例](config.example.json) 设置目录映射，并在清单中增加 `version`。

`sections` 按数组顺序写入。每段可包含 `heading`、`paragraphs` 和一张 `image`。图片使用清单目录下的 PNG 或 JPEG 相对路径。同段的文字出现在截图下方。

```powershell
& ./scripts/Sync-Wiki.ps1 -ManifestPath 'C:/work/figma-sync.json'
& ./scripts/Sync-Wiki.ps1 -ManifestPath 'C:/work/figma-sync.json' -Publish
```

第一条命令只读，第二条发布并回读。默认在清单旁生成 `.wiki-results.csv`，记录页面链接、状态和错误原因。

## 排查

- **Figma 文件打不开**。确认连接的是能访问该文件的账号，再用原链接验证。
- **Wiki 返回 401 或 403**。401 优先检查 PAT，403 优先检查目标空间与页面权限。
- **连接超时**。检查本机能否访问公司网络中的 Wiki。
- **报告内容冲突或待核验**。先打开报告中的 Wiki 链接核对现有正文，再决定是否重试。

仓库只包含 Skill、脚本和示例。实际 Wiki 配置、任务清单和截图保存在本机工作目录。
