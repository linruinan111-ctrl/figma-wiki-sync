# Figma → Confluence Wiki

这个 Codex Skill 将 Figma 的 Page 同步为 Confluence Data Center 子页。Codex 负责读取 Figma 和确认目录。PowerShell 脚本负责查重、发布和通过 API 读回结果。

## 换一台 Windows 电脑

1. 在 GitHub 下载这个私有仓库的 ZIP，或用已登录 GitHub 的 Git 克隆仓库。
2. 将解压后的文件夹安装为 Codex 用户级 Skill `figma-wiki-sync`。安装路径是 `$env:CODEX_HOME/skills/figma-wiki-sync`，未设置 `CODEX_HOME` 时是 `$env:USERPROFILE/.codex/skills/figma-wiki-sync`。确认 `SKILL.md` 直接位于该文件夹下。Codex 若尚未显示新 Skill，重新打开客户端。
3. 在 Codex 连接有目标文件权限的 Figma 账号。把 [config.example.json](config.example.json) 复制为 Skill 根目录中的 `config.local.json`，填入 Wiki 的 HTTPS 基址、空间 Key 和分类对应的父页 ID。已有电脑上的同名配置可以直接复制到新电脑。打开 Wiki 父页，通常可从 URL 中的 `pageId` 读到 ID。
4. 在 Wiki 中打开 **头像 → 设置 → 个人访问令牌**，创建一个用于这台电脑的 PAT。在 Windows PowerShell 中运行一次下面的初始化命令，按遮蔽提示输入令牌。清单须至少包含一个目录已确认的 Figma Page。脚本先执行只读验证，再把令牌保存到当前 Windows 用户的凭据管理器。

```powershell
& './scripts/Sync-Wiki.ps1' -ManifestPath 'C:/path/to/manifest.json' -StorePersonalAccessToken
```

命令假设当前目录是 Skill 根目录。Windows 若限制脚本运行，可用 Codex 或以进程级执行策略运行同一个脚本，遵守本机的组织策略。

## 调用

在 Codex 输入 **`$figma-wiki-sync` 将 V5.21 同步到 Wiki**，或直接附上 Figma 文件链接。也可以要求只核对某一版，或单独发布一个 Page。

独立运行脚本时，按 [manifest.example.json](manifest.example.json) 准备清单。可用 `folder` 指定一个已配置的分类。用 `skip` 列出明确要跳过的 Figma Page ID。

```powershell
# 只读预演
& './scripts/Sync-Wiki.ps1' -ManifestPath 'C:/path/to/manifest.json'

# 发布清单中目录明确且尚未创建的子页
& './scripts/Sync-Wiki.ps1' -ManifestPath 'C:/path/to/manifest.json' -Publish
```

CSV 默认保存到清单所在位置，可通过 `-ReportPath` 指定路径。脚本每次从凭据管理器取 PAT，有效期内复用。Windows 凭据是按本机用户保存的，换电脑或换 Windows 用户需要再初始化一次。把配置、真实发布清单、报告和令牌留在自己的工作环境。
