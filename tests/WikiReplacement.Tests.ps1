$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/WikiContent.ps1')
function Test-WikiPage($Page, $Entry) { return $true }
function Add-WikiScreenshot { throw 'Unexpected attachment write' }
function Invoke-WikiApi($Path, $Method, $Payload) {
    if ($Method) { throw "Unexpected Wiki mutation: $Method" }
    return $script:Page
}
function Assert-Status($Expected) {
    $actual = Sync-WikiBody '42' $entry
    if ($actual -cne $Expected) { throw "Expected '$Expected', got '$actual'" }
}
$prefix = '<p><a href="https://example.invalid/design">需求链接</a></p>'
$heading = '<h2>Figma 同步内容</h2>'
$old = $heading + '<p>Old screenshot caption</p>'
$new = $heading + '<p>New screenshot caption</p>'
$script:Page = @{ title='Fixture'; version=@{ number=7 }; body=@{ storage=@{ value=$prefix+$old+'<p>Manual QA note</p>' }; view=@{ value='' } } }
$entry = @{ WikiVersion=0; ExpectedVersion=7; Plan=@{ Body=$new; Files=@{} } }
$Publish = $true
$ReplaceManagedContent = $true
Assert-Status 'Replacement blocked: synced section has no reliable end boundary'
$Publish = $false
Assert-Status 'Replacement blocked: synced section has no reliable end boundary'
$entry.ExpectedVersion = 6
Assert-Status 'Wiki version changed or expectedVersion missing'
$ReplaceManagedContent = $false
Assert-Status 'Existing synced content differs'
$script:Page.body.storage.value = $prefix+$new
Assert-Status 'Already published with content'
$script:Page.body.storage.value = $prefix
Assert-Status 'Ready to add content'
Write-Output '6 offline checks passed; no Wiki mutation'
