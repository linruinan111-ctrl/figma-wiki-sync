[CmdletBinding()]
param(
    [switch]$CheckConnection,
    [string]$WikiPageUrl,
    [string]$DiscoverFromPageId,
    [switch]$ReplaceManagedContent,
    [string]$ManifestPath,
    [string]$ConfigPath = '',
    [string]$ReportPath = '',
    [switch]$Publish,
    [switch]$StorePersonalAccessToken,
    [securestring]$PersonalAccessToken
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$ConfigPath) { $ConfigPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'config.local.json' }
if ($ManifestPath -and !$ReportPath) { $ReportPath = [IO.Path]::ChangeExtension($ManifestPath, '.wiki-results.csv') }
$createConfig = $WikiPageUrl -and !(Test-Path -LiteralPath $ConfigPath)
if ($WikiPageUrl) {
    $destinationUri = [uri]$WikiPageUrl
    if ($ManifestPath -or $DiscoverFromPageId -or !$destinationUri.IsAbsoluteUri -or
        $destinationUri.Scheme -ne 'https' -or $destinationUri.UserInfo -or
        $destinationUri.AbsolutePath -notmatch '/pages/viewpage\.action$' -or
        $destinationUri.Query -notmatch '(?:^\?|&)pageId=(\d+)(?:&|$)') {
        throw 'Setup expects the canonical HTTPS Wiki page URL with pageId.'
    }
    $DiscoverFromPageId = $Matches[1]
    $destinationBase = $destinationUri.GetLeftPart([UriPartial]::Path) -replace '/pages/viewpage\.action$', ''
}
$config = if ($createConfig) {
    [pscustomobject]@{ baseUrl = $destinationBase; spaceKey = ''; folders = [pscustomobject]@{} }
} else {
    Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
}
if ($WikiPageUrl -and $config.baseUrl.TrimEnd('/') -ine $destinationBase) {
    throw 'The Wiki URL differs from this configuration. Use a separate -ConfigPath for that instance.'
}
$baseUri = [uri]$config.baseUrl
if (!$baseUri.IsAbsoluteUri -or $baseUri.Scheme -ne 'https' -or $baseUri.UserInfo -or $baseUri.Query -or $baseUri.Fragment) {
    throw 'config.baseUrl must be an HTTPS Confluence base URL.'
}
$wiki = $baseUri.AbsoluteUri.TrimEnd('/')
$credentialTarget = "Codex/Confluence/$($baseUri.Authority)$($baseUri.AbsolutePath.TrimEnd('/'))/PAT"
$space = [string]$config.spaceKey
if ((!$DiscoverFromPageId -or ($space -and !$WikiPageUrl)) -and $space -notmatch '^[A-Za-z0-9_~-]+$') { throw 'Invalid Confluence space key.' }
$parents = @{}
foreach ($folder in $config.folders.PSObject.Properties) {
    if ([string]$folder.Value -notmatch '^\d+$') { throw "Invalid parent page ID for $($folder.Name)." }
    $parents[$folder.Name] = [string]$folder.Value
}
$setupOnly = !$ManifestPath
if ($setupOnly -and !$CheckConnection -and !$DiscoverFromPageId -and !$StorePersonalAccessToken) {
    throw 'Use -ManifestPath for publishing or -CheckConnection for setup.'
}
if (($setupOnly -and $Publish) -or ($ManifestPath -and ($CheckConnection -or $DiscoverFromPageId)) -or
    ($ReplaceManagedContent -and !$Publish) -or
    ($DiscoverFromPageId -and $DiscoverFromPageId -notmatch '^\d+$')) {
    throw 'Invalid setup or publishing options.'
}
. (Join-Path $PSScriptRoot 'WikiContent.ps1')
$entries = @()
$targetParents = @($parents.Values | Sort-Object -Unique)
if (!$setupOnly) {
    $manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $release = if ($manifest.PSObject.Properties['version']) { [string]$manifest.version } else { '' }
    if (($release -and $release -notmatch '^\d+(\.\d+)+$') -or $manifest.fileKey -notmatch '^[a-zA-Z0-9]+$') {
        throw 'The manifest needs a Figma file key and, for release sync, a valid version.'
    }
    $sourceType = if ($manifest.PSObject.Properties['sourceType']) { [string]$manifest.sourceType } else { 'design' }
    if ($sourceType -notin @('design','board','slides','proto')) { throw 'Unsupported Figma link type.' }
    if ($manifest.PSObject.Properties['spaceKey']) {
        $space = [string]$manifest.spaceKey
        if ($space -notmatch '^[A-Za-z0-9_~-]+$') { throw 'Invalid destination Wiki space key.' }
    }
    $entries = foreach ($page in $manifest.pages) {
        if ($page.id -notmatch '^\d+:\d+$' -or [string]::IsNullOrWhiteSpace($page.title)) {
            throw 'Invalid Figma page in manifest.'
        }
        $parent = ''
        $state = 'Needs folder'
        $destination = $(if ($page.PSObject.Properties['wikiPageId']) { [string]$page.wikiPageId })
        $title = $page.title.Trim()
        if ($title -match '^-{3,}.*-{3,}$' -or ($manifest.PSObject.Properties['skip'] -and $manifest.skip -contains $page.id)) {
            $state = 'Skipped'
        } elseif ($destination) {
            if ($destination -notmatch '^\d+$' -or !$page.PSObject.Properties['sections'] -or
                $page.PSObject.Properties['parentId'] -or $page.PSObject.Properties['folder']) {
                throw 'An existing destination needs a numeric wikiPageId and sections, without parentId or folder.'
            }
            $state = 'Pending check'
        } elseif ($page.PSObject.Properties['parentId']) {
            $parent = [string]$page.parentId
            if ($parent -notmatch '^\d+$') { throw 'Invalid destination parentId.' }
            $state = 'Pending check'
        } elseif ($page.PSObject.Properties['folder']) {
            if (!$page.folder -or !$parents.ContainsKey($page.folder)) {
                throw "Unknown Wiki folder for Figma page $($page.id)."
            }
            $parent = $parents[$page.folder]
            $state = 'Pending check'
        } elseif ($title -match '^【([^】]+)】' -and $parents.ContainsKey($Matches[1])) {
            $parent = $parents[$Matches[1]]
            $state = 'Pending check'
        }
        $node = $page.id.Replace(':', '-')
        [pscustomobject]@{
            Status = $state
            Title = $(if ($release) { "【$release】$title" } else { $title })
            FigmaPageId = $page.id
            FigmaUrl = $(if ($release -and $sourceType -eq 'design') { "https://www.figma.com/design/$($manifest.fileKey)/V${release}?node-id=$node" } else { "https://www.figma.com/$sourceType/$($manifest.fileKey)/wiki?node-id=$node" })
            ParentId = $parent
            Destination = $destination
            WikiUrl = ''
            WikiVersion = ''
            ExpectedVersion = $(if ($page.PSObject.Properties['expectedVersion']) { $page.expectedVersion })
            Reason = ''
            Plan = $(if ($state -eq 'Pending check' -and $page.PSObject.Properties['sections']) {
                ConvertTo-WikiPlan $page.sections (Split-Path (Resolve-Path -LiteralPath $ManifestPath).Path -Parent)
            })
        }
    }
    if ($entries | Group-Object Title | Where-Object Count -gt 1) {
        throw 'Duplicate Wiki titles in manifest.'
    }
    $targetParents = @($entries | Where-Object { $_.Status -eq 'Pending check' -and $_.ParentId } | Select-Object -ExpandProperty ParentId -Unique)
    if (!($entries | Where-Object Status -eq 'Pending check')) {
        throw 'The manifest has no pages with a resolved Wiki folder.'
    }
}

function Invoke-WikiApi([string]$Path, [string]$Method = 'Get', $Body) {
    $request = @{
        Uri = "$wiki$Path"
        Method = $Method
        Headers = $headers
        TimeoutSec = 20
        MaximumRedirection = 0
    }
    if ($null -ne $Body) {
        $request.ContentType = 'application/json; charset=utf-8'
        $request.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 8 -Compress))
    }
    $response = Invoke-WebRequest @request -UseBasicParsing
    [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray()) | ConvertFrom-Json
}

function Find-WikiPage([string]$Title) {
    $escaped = [Uri]::EscapeDataString($Title)
    $result = Invoke-WikiApi "/rest/api/content?spaceKey=$space&type=page&status=current&title=$escaped&expand=ancestors,body.storage"
    if ($result._links.PSObject.Properties['next']) {
        throw 'Unexpected pagination for an exact title lookup.'
    }
    @($result.results | Where-Object { $_.title -ceq $Title })
}

function Get-VersionWikiPages {
    $cql = 'space = "' + $space + '" AND type = page AND title ~ "' + $manifest.version + '"'
    $escaped = [Uri]::EscapeDataString($cql)
    $pageSize = 50
    $offset = 0
    do {
        $result = Invoke-WikiApi "/rest/api/content/search?cql=$escaped&limit=$pageSize&start=$offset&expand=ancestors,body.storage"
        $result.results
        $offset += $result.size
    } while ($result.size -gt 0 -and $result._links.PSObject.Properties['next'])
}

function Test-WikiPage($Page, $Entry) {
    if ($Page.title -cne $Entry.Title -or !$Page.ancestors -or
        [string]$Page.ancestors[-1].id -ne $Entry.ParentId) {
        return $false
    }
    $links = [regex]::Matches($Page.body.storage.value, '(?is)<a\b[^>]*\bhref="([^"]+)"[^>]*>\s*需求链接\s*</a>')
    if ($links.Count -ne 1) { return $false }
    $url = $null
    $href = [Net.WebUtility]::HtmlDecode($links[0].Groups[1].Value)
    if (![Uri]::TryCreate($href, [UriKind]::Absolute, [ref]$url)) { return $false }
    if ($url.Scheme -ne 'https' -or $url.Host -notin @('www.figma.com', 'figma.com') -or
        $url.AbsolutePath -cnotmatch "^/(design|board|slides|proto)/$($manifest.fileKey)(/|$)") {
        return $false
    }
    $node = $Entry.FigmaPageId.Replace(':', '-')
    return ($url.Query -match "(^\?|&)node-id=$node(&|$)")
}

if ($StorePersonalAccessToken -and $Publish) {
    throw 'Credential setup runs a read-only preview. Run publishing separately.'
}
if ($StorePersonalAccessToken -or !$PersonalAccessToken) {
    . (Join-Path $PSScriptRoot 'WikiCredential.ps1')
}
$readStoredToken = !$PersonalAccessToken -and !$StorePersonalAccessToken
if ($StorePersonalAccessToken -and !$PersonalAccessToken) {
    $PersonalAccessToken = Read-Host 'New Confluence PAT' -AsSecureString
} elseif ($readStoredToken) {
    $PersonalAccessToken = [CodexWiki.WindowsCredential]::Read($credentialTarget)
    if (!$PersonalAccessToken) {
        throw "No Wiki PAT in Windows Credential Manager. Run this script with -StorePersonalAccessToken to save one."
    }
}
$token = [pscredential]::new('token', $PersonalAccessToken).GetNetworkCredential().Password
if ([string]::IsNullOrWhiteSpace($token)) { throw 'No token entered.' }
$headers = @{ Authorization = "Bearer $($token.Trim())"; Accept = 'application/json' }
$token = $null
try {
    if ($DiscoverFromPageId) {
        $root = Invoke-WikiApi "/rest/api/content/${DiscoverFromPageId}?expand=space"
        if ($root.id -ne $DiscoverFromPageId -or $root.status -ne 'current' -or ($space -and !$WikiPageUrl -and $root.space.key -ne $space)) {
            throw 'Discovery root does not match the configured Wiki space.'
        }
        $children = @(for ($start = 0; ; ) {
            $response = Invoke-WikiApi "/rest/api/content/$DiscoverFromPageId/child/page?start=$start&limit=50"
            $response.results | Select-Object id, title
            $start += $response.size
            if ($response.size -eq 0 -or !$response._links.PSObject.Properties['next']) { break }
        })
        [pscustomobject]@{ SpaceKey = $root.space.key; RootTitle = $root.title; Children = $children } | ConvertTo-Json -Depth 4
    } elseif ($setupOnly -and $targetParents.Count -eq 0) {
        $verifiedSpace = Invoke-WikiApi "/rest/api/space/$space"
        if ($verifiedSpace.key -cne $space) { throw 'Wiki space verification failed.' }
    }
    foreach ($parentId in $targetParents) {
        $parentPage = Invoke-WikiApi "/rest/api/content/${parentId}?expand=space"
        if ($parentPage.id -ne $parentId -or $parentPage.space.key -ne $space -or $parentPage.status -ne 'current') {
            throw "Wiki parent $parentId must be a current page in space $space."
        }
    }
    if (!$setupOnly) {
        $versionPages = @(if ($release -and ($entries | Where-Object ParentId)) { Get-VersionWikiPages })
        if ($Publish -and $targetParents.Count -and !(Find-WikiPage $parentPage.title | Where-Object id -eq $parentPage.id)) {
            throw 'Exact-title lookup did not return the known Wiki page.'
        }
        foreach ($entry in $entries) {
            if ($entry.Status -ne 'Pending check') { continue }
            if ($entry.Destination) {
                $entry.WikiUrl = "$wiki/pages/viewpage.action?pageId=$($entry.Destination)"
                try { $entry.Status = Add-ToExistingWikiPage $entry } catch {
                    $entry.Status = 'Content write unverified'
                    $entry.Reason = $_.Exception.Message
                }
                continue
            }
            $existing = @($versionPages | Where-Object { $_.title -ceq $entry.Title })
            if ($existing.Count -eq 0) { $existing = @(Find-WikiPage $entry.Title) }
            if ($existing.Count -gt 0) {
                $entry.Status = 'Conflict'
                if ($existing.Count -eq 1) {
                    $entry.WikiUrl = "$wiki/pages/viewpage.action?pageId=$($existing[0].id)"
                    if (Test-WikiPage $existing[0] $entry) {
                        $entry.Status = 'Already exists'
                        if ($entry.Plan) {
                            try { $entry.Status = Sync-WikiBody $existing[0].id $entry } catch { $entry.Status = 'Content write unverified'; $entry.Reason = $_.Exception.Message }
                        }
                    }
                }
            } elseif (!$Publish) {
                $entry.Status = 'Ready to publish'
            } else {
                $href = [Net.WebUtility]::HtmlEncode($entry.FigmaUrl)
                $payload = @{
                    type = 'page'
                    title = $entry.Title
                    space = @{ key = $space }
                    ancestors = @(@{ id = [long]$entry.ParentId })
                    body = @{ storage = @{
                        value = "<p><a href=`"$href`">需求链接</a></p>"
                        representation = 'storage'
                    } }
                }
                $entry.Status = 'Publish unverified'
                try {
                    $created = Invoke-WikiApi '/rest/api/content' 'Post' $payload
                    $entry.WikiUrl = "$wiki/pages/viewpage.action?pageId=$($created.id)"
                    $verified = Invoke-WikiApi "/rest/api/content/$($created.id)?expand=ancestors,body.storage"
                    if (Test-WikiPage $verified $entry) { $entry.Status = 'Published' }
                } catch {
                    # An interrupted POST may already have created the page. Never resend it here.
                    $found = @(Find-WikiPage $entry.Title)
                    if ($found.Count -eq 1 -and (Test-WikiPage $found[0] $entry)) {
                        $entry.WikiUrl = "$wiki/pages/viewpage.action?pageId=$($found[0].id)"
                        $entry.Status = 'Published and recovered'
                    } else { throw }
                }
                if ($entry.Status -eq 'Publish unverified') { throw "Unable to verify $($entry.Title)." }
                if ($entry.Plan) {
                    $pageId = ([uri]$entry.WikiUrl).Query -replace '^\?pageId=', ''
                    try { $entry.Status = Sync-WikiBody $pageId $entry } catch { $entry.Status = 'Content write unverified'; $entry.Reason = $_.Exception.Message }
                }
            }
        }
    }
    if ($StorePersonalAccessToken) {
        [CodexWiki.WindowsCredential]::Write($credentialTarget, $PersonalAccessToken)
        Write-Host "Stored Wiki PAT in Windows Credential Manager: $credentialTarget"
    } elseif ($readStoredToken) {
        Write-Host "Used Wiki PAT from Windows Credential Manager: $credentialTarget"
    }
    if ($createConfig) {
        $config.spaceKey = $root.space.key
        $config | ConvertTo-Json -Depth 4 | Out-File -LiteralPath $ConfigPath -Encoding UTF8 -NoClobber
        Write-Host "Saved local Wiki configuration: $ConfigPath"
    }
} finally {
    $headers.Clear()
    if ($readStoredToken) { $PersonalAccessToken.Dispose() }
    if ($ReportPath) { $entries | Select-Object Status,Title,FigmaPageId,FigmaUrl,ParentId,WikiUrl,WikiVersion,Reason | Export-Csv -LiteralPath $ReportPath -NoTypeInformation -Encoding UTF8 }
}
$entries | Group-Object Status | Select-Object Count, Name | Format-Table -AutoSize







