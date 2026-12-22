function ConvertTo-WikiParagraphs($Paragraphs) {
    foreach ($paragraph in $Paragraphs) {
        if ($paragraph -isnot [string]) { throw 'Paragraphs must contain strings.' }
        if (![string]::IsNullOrWhiteSpace($paragraph)) {
            '<p>' + ([Net.WebUtility]::HtmlEncode($paragraph) -replace '\r\n|\r|\n', '<br />') + '</p>'
        }
    }
}

function ConvertTo-WikiPlan($Sections, [string]$ManifestDirectory) {
    if ($Sections -isnot [array] -or $Sections.Count -eq 0) { throw 'sections must be a nonempty array.' }
    $files = @{}
    $html = foreach ($section in $Sections) {
        if ($section.PSObject.Properties['heading'] -and $section.heading) {
            '<h3>' + [Net.WebUtility]::HtmlEncode($section.heading) + '</h3>'
        }
        if ($section.PSObject.Properties['image']) {
            $relative = [string]$section.image
            $root = [IO.Path]::GetFullPath($ManifestDirectory).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
            $path = [IO.Path]::GetFullPath((Join-Path $root $relative))
            if ([IO.Path]::IsPathRooted($relative) -or !$path.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
                throw 'Screenshot paths must be relative to the manifest directory.'
            }
            $file = Get-Item -LiteralPath $path
            $extension = $file.Extension.ToLowerInvariant()
            if ($file.PSIsContainer -or $extension -notin @('.png', '.jpg', '.jpeg') -or !$file.Length) {
                throw 'A screenshot must be a nonempty PNG or JPEG file.'
            }
            $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
            $name = "figma-${hash}$extension"
            $files[$name] = $file
            "<p><ac:image ac:width=`"900`"><ri:attachment ri:filename=`"$name`" /></ac:image></p>"
        }
        if ($section.PSObject.Properties['paragraphs']) {
            ConvertTo-WikiParagraphs $section.paragraphs
        }
    }
    if (!$html) { throw 'No requirement text or screenshots were supplied.' }
    @{ Body = '<h2>Figma 同步内容</h2>' + ($html -join ''); Files = $files }
}

function Add-WikiScreenshot([string]$PageId, [string]$Name, [IO.FileInfo]$File) {
    $path = "/rest/api/content/$PageId/child/attachment"
    $match = @((Invoke-WikiApi "${path}?filename=$Name").results | Where-Object title -ceq $Name)
    if ($match.Count -eq 0) {
        Add-Type -AssemblyName System.Net.Http
        $handler = [Net.Http.HttpClientHandler]::new()
        $handler.AllowAutoRedirect = $false
        $client = [Net.Http.HttpClient]::new($handler)
        $client.Timeout = [TimeSpan]::FromSeconds(60)
        $request = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post, "$wiki$path")
        try {
            $form = [Net.Http.MultipartFormDataContent]::new()
            $request.Content = $form
            $filePart = [Net.Http.StreamContent]::new($File.OpenRead())
            $mediaType = if ($File.Extension -ieq '.png') { 'image/png' } else { 'image/jpeg' }
            $filePart.Headers.ContentType = [Net.Http.Headers.MediaTypeHeaderValue]::new($mediaType)
            $form.Add($filePart, 'file', $Name)
            $null = $request.Headers.TryAddWithoutValidation('Authorization', $headers.Authorization)
            $null = $request.Headers.TryAddWithoutValidation('X-Atlassian-Token', 'nocheck')
            try {
                $response = $client.SendAsync($request).GetAwaiter().GetResult()
                try { $null = $response.EnsureSuccessStatusCode() } finally { $response.Dispose() }
            } catch {
                # Check the attachment after a timeout before considering a retry.
                $match = @((Invoke-WikiApi "${path}?filename=$Name").results | Where-Object title -ceq $Name)
                if (!$match.Count) { throw }
            }
        } finally {
            $request.Dispose()
            $client.Dispose()
        }
        $match = @((Invoke-WikiApi "${path}?filename=$Name").results | Where-Object title -ceq $Name)
    }
    if ($match.Count -ne 1 -or $match[0].extensions.fileSize -ne $File.Length) {
        throw "Screenshot attachment verification failed: $Name"
    }
}

function Get-WikiText([string]$Html) {
    [Net.WebUtility]::HtmlDecode(($Html -replace '(?i)<br\s*/?>', "`n" -replace '<[^>]+>', '')).Trim()
}

function Test-WikiBodyPlan($Page, $Entry) {
    if (!(Test-WikiPage $Page $Entry)) { return $false }
    $html = $Page.body.storage.value
    $index = $html.IndexOf('<h2>Figma 同步内容</h2>', [StringComparison]::Ordinal)
    if ($index -lt 0 -or (Get-WikiText $html.Substring($index)) -cne (Get-WikiText $Entry.Plan.Body)) { return $false }
    $pattern = 'ri:filename="([^"]+)"'
    $expected = @([regex]::Matches($Entry.Plan.Body, $pattern) | ForEach-Object { $_.Groups[1].Value })
    $actual = @([regex]::Matches($html.Substring($index), $pattern) | ForEach-Object { $_.Groups[1].Value })
    return (($expected -join '|') -ceq ($actual -join '|'))
}

function Test-WikiScreenshots($Page, $Files) {
    foreach ($name in $Files.Keys) {
        if ($Page.body.view.value -notmatch ('<img\b[^>]*' + [regex]::Escape($name))) { return $false }
    }
    return $true
}

function Sync-WikiBody([string]$PageId, $Entry) {
    $path = "/rest/api/content/$PageId"
    $page = Invoke-WikiApi "${path}?expand=ancestors,body.storage,body.view,version"
    if (!(Test-WikiPage $page $Entry)) { return 'Conflict' }
    $Entry.WikiVersion = $page.version.number
    $html = $page.body.storage.value
    $index = $html.IndexOf('<h2>Figma 同步内容</h2>', [StringComparison]::Ordinal)
    if (Test-WikiBodyPlan $page $Entry) {
        if (!(Test-WikiScreenshots $page $Entry.Plan.Files)) { return 'Screenshot rendering unverified' }
        return 'Already published with content'
    }
    if ($index -ge 0) {
        if (!$ReplaceManagedContent) { return 'Existing synced content differs' }
        if ($Entry.ExpectedVersion -ne $page.version.number) { return 'Wiki version changed or expectedVersion missing' }
        # Legacy child pages have no end marker; the suffix may include manual edits.
        return 'Replacement blocked: synced section has no reliable end boundary'
    }
    if ($html -cnotmatch '^\s*<p>\s*<a\b[^>]*>\s*需求链接\s*</a>\s*</p>\s*$') {
        return 'Existing body needs review'
    }
    if (!$Publish) { return 'Ready to add content' }
    foreach ($name in $Entry.Plan.Files.Keys) {
        Add-WikiScreenshot $PageId $name $Entry.Plan.Files[$name]
    }
    $payload = @{
        id = $PageId
        type = 'page'
        title = $page.title
        version = @{ number = $page.version.number + 1; minorEdit = $true }
        body = @{ storage = @{ representation = 'storage'; value = $html + $Entry.Plan.Body } }
    }
    try {
        $null = Invoke-WikiApi $path 'Put' $payload
    } catch {
        $after = Invoke-WikiApi "${path}?expand=ancestors,body.storage,body.view,version"
        if (!(Test-WikiBodyPlan $after $Entry)) { throw }
    }
    $after = Invoke-WikiApi "${path}?expand=ancestors,body.storage,body.view,version"
    if (!(Test-WikiBodyPlan $after $Entry)) { return 'Content write unverified' }
    if (!(Test-WikiScreenshots $after $Entry.Plan.Files)) { return 'Screenshot rendering unverified' }
    $Entry.WikiVersion = $after.version.number
    'Published with content'
}



function Add-ToExistingWikiPage($Entry) {
    $path = "/rest/api/content/$($Entry.Destination)"
    $query = "${path}?expand=space,body.storage,body.view,version"
    $page = Invoke-WikiApi $query
    if ($page.id -ne $Entry.Destination -or $page.space.key -cne $space -or $page.status -ne 'current') {
        return 'Destination Wiki page or space does not match'
    }
    $Entry.WikiVersion = $page.version.number
    $href = [Net.WebUtility]::HtmlEncode($Entry.FigmaUrl)
    $title = [Net.WebUtility]::HtmlEncode($Entry.Title)
    $heading = "<h2>$title</h2>"
    $content = $heading + "<p><a href=`"$href`">需求链接</a></p>" + $Entry.Plan.Body.Substring('<h2>Figma 同步内容</h2>'.Length)
    $original = $page.body.storage.value
    # A matching source link anywhere in the destination prevents duplicate append.
    if ($original -match [regex]::Escape($href) -or $original.Contains($heading)) {
        if ($original.Contains($content) -and (Test-WikiScreenshots $page $Entry.Plan.Files)) {
            return 'Already published with content'
        }
        return 'Existing source or heading needs review'
    }
    if (!$Publish) { return 'Ready to append to existing page' }
    foreach ($name in $Entry.Plan.Files.Keys) {
        Add-WikiScreenshot $Entry.Destination $name $Entry.Plan.Files[$name]
    }
    $payload = @{
        id = $Entry.Destination
        type = 'page'
        title = $page.title
        version = @{ number = $page.version.number + 1; minorEdit = $true }
        body = @{ storage = @{ representation = 'storage'; value = $original + $content } }
    }
    try { $null = Invoke-WikiApi $path 'Put' $payload } catch {
        $after = Invoke-WikiApi $query
        if (!$after.body.storage.value.Contains($content)) { throw }
    }
    $after = Invoke-WikiApi $query
    $Entry.WikiVersion = $after.version.number
    if ($after.title -cne $page.title -or $after.space.key -cne $space -or
        !$after.body.storage.value.StartsWith($original,[StringComparison]::Ordinal) -or
        !$after.body.storage.value.Contains($content) -or !(Test-WikiScreenshots $after $Entry.Plan.Files)) {
        return 'Append verification needed'
    }
    'Appended and verified'
}
