<#
.SYNOPSIS
    Tests whether checkpoint*.patch files are "sound" for a source folder.

.DESCRIPTION
    For every patch it does the following, WITHOUT touching your folder
    (all work happens on a temporary copy of just the affected files):

      1. Decodes the patch (UTF-16 / UTF-8 BOM / CRLF damage from PowerShell
         redirection is detected and repaired in memory) and rewrites the file
         paths to plain  a/<relative path>  b/<relative path>.
      2. Checks the patch is structurally valid (every @@ hunk has the line
         counts its header promises).
      3. Checks your folder is the base the patch was made from: each file's
         git blob hash must match the pre-image hash in the patch's "index" line,
         files being modified must exist, files being added must not.
      4. Runs  git apply  on the temporary copy.
      5. Re-hashes every patched file and compares with the post-image hash in
         the "index" line.  This catches silent corruption (mojibake, dropped
         comments, wrong line endings) that "git apply" alone would accept.

    A patch is SOUND only if all of the above pass.

.EXAMPLE
    .\Test-Patches.ps1

.EXAMPLE
    .\Test-Patches.ps1 -Folder 'C:\Dev\Minecraft-infinite\4jminecraft-source' -PatchDir 'C:\Dev\patches'

.EXAMPLE
    # also write repaired UTF-8/LF/a-b-path copies of every SOUND patch
    .\Test-Patches.ps1 -ExportClean .\clean
#>
[CmdletBinding()]
param(
    [string]$Folder      = 'C:\Dev\Minecraft-infinite\4jminecraft-source',
    [string]$PatchDir    = '',
    [string]$Filter      = 'checkpoint*.patch',
    [string]$ExportClean = ''
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrEmpty($PatchDir)) {
    if ($PSScriptRoot) { $PatchDir = $PSScriptRoot } else { $PatchDir = (Get-Location).Path }
}

$Latin1 = [Text.Encoding]::GetEncoding(28591)   # 1 byte <-> 1 char, lossless round-trip

# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------
function Invoke-Git {
    param([string[]]$GitArgs, [string[]]$StdIn = $null)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($null -ne $StdIn) { $out = $StdIn | & git @GitArgs 2>&1 }
        else                  { $out = & git @GitArgs 2>&1 }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $old }
    $text = @()
    foreach ($o in @($out)) { if ($null -ne $o) { $text += ([string]$o).TrimEnd() } }
    return [pscustomobject]@{ Code = $code; Out = $text }
}

# git blob hashes (raw bytes, no CRLF/clean filters) for a list of relative paths under $Dir
function Get-BlobHashes {
    param([string]$Dir, [string[]]$RelPaths)
    $map = @{}
    if ($RelPaths.Count -eq 0) { return $map }
    $r = Invoke-Git -GitArgs @('-C', $Dir, 'hash-object', '--no-filters', '--stdin-paths') -StdIn $RelPaths
    $hashes = @($r.Out | Where-Object { $_ -match '^[0-9a-f]{40}$' })
    if ($r.Code -ne 0 -or $hashes.Count -ne $RelPaths.Count) {
        throw "git hash-object failed: $($r.Out -join ' | ')"
    }
    for ($i = 0; $i -lt $RelPaths.Count; $i++) { $map[$RelPaths[$i]] = $hashes[$i] }
    return $map
}

function Get-PatchText {
    param([string]$Path)
    $b = [IO.File]::ReadAllBytes($Path)
    $enc = 'UTF-8'
    if ($b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE) {
        $enc  = 'UTF-16LE'
        $text = $Latin1.GetString([Text.Encoding]::UTF8.GetBytes([Text.Encoding]::Unicode.GetString($b, 2, $b.Length - 2)))
    } elseif ($b.Length -ge 2 -and $b[0] -eq 0xFE -and $b[1] -eq 0xFF) {
        $enc  = 'UTF-16BE'
        $text = $Latin1.GetString([Text.Encoding]::UTF8.GetBytes([Text.Encoding]::BigEndianUnicode.GetString($b, 2, $b.Length - 2)))
    } elseif ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) {
        $enc  = 'UTF-8+BOM'
        $text = $Latin1.GetString($b, 3, $b.Length - 3)
    } else {
        $text = $Latin1.GetString($b)
    }
    # Whole-file CRLF (every header line ends in CR) = PowerShell/Windows damage, not real content.
    $crlf = $false
    $nl = $text.IndexOf([char]10)
    if ($nl -gt 0 -and $text[$nl - 1] -eq [char]13) {
        $crlf = $true
        $text = $text.Replace("`r`n", "`n")
    }
    return [pscustomobject]@{ Text = $text; Encoding = $enc; Crlf = $crlf }
}

function ConvertFrom-GitQuoted {
    param([string]$s)
    $s = $s.Trim()
    if ($s.Length -ge 2 -and $s[0] -eq '"' -and $s[$s.Length - 1] -eq '"') {
        $s = $s.Substring(1, $s.Length - 2)
        $s = [regex]::Replace($s, '\\([0-7]{3}|[\\"tnr])', {
            param($m)
            $v = $m.Groups[1].Value
            switch ($v) {
                't'     { "`t" }
                'n'     { "`n" }
                'r'     { "`r" }
                '\'     { '\' }
                '"'     { '"' }
                default { [string][char][Convert]::ToInt32($v, 8) }
            }
        })
    }
    return $s
}

function ConvertTo-DiffPath {
    param([string]$raw)
    $p = (ConvertFrom-GitQuoted $raw).Replace('\', '/')
    if ($p -match '^[ab]/') { $p = $p.Substring(2) }
    return $p
}

function Get-RelPath {
    param([string]$ARaw, [string]$BRaw)
    $a = $null; $b = $null
    if ($ARaw -and $ARaw -ne '/dev/null') { $a = ConvertTo-DiffPath $ARaw }
    if ($BRaw -and $BRaw -ne '/dev/null') { $b = ConvertTo-DiffPath $BRaw }
    if ($a -and $b) {
        # longest common path suffix: drops differing base/checkpoint folder prefixes
        $sa = $a.Split('/'); $sb = $b.Split('/')
        $i = $sa.Length - 1; $j = $sb.Length - 1; $keep = @()
        while ($i -ge 0 -and $j -ge 0 -and $sa[$i] -ceq $sb[$j]) { $keep = ,$sa[$i] + $keep; $i--; $j-- }
        if ($keep.Count -gt 0) { $rel = $keep -join '/' } else { $rel = $b }
    } elseif ($b) { $rel = $b } else { $rel = $a }
    if (-not $rel) { return $null }
    $rel = [regex]::Replace($rel, '^_patch_(?:old|new)/', '')
    $rel = [regex]::Replace($rel, '^[A-Za-z]:/(?:.*?/)?(?:4jminecraft-source|Minecraft-LCE-infinite-[^/]+)/', '')
    if ($rel -match '^(?:/|[A-Za-z]:)' -or $rel -match '(?:^|/)\.\.(?:/|$)' -or $rel -eq '') { return $null }
    return $rel
}

# Splits a patch into per-file sections and validates every hunk's line counts.
function Read-PatchStructure {
    param([string[]]$Lines)
    $secs   = New-Object 'System.Collections.Generic.List[object]'
    $errs   = New-Object 'System.Collections.Generic.List[string]'
    $hunkRe = [regex]'^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@'
    $idxRe  = [regex]'^index ([0-9a-fA-F]+)\.\.([0-9a-fA-F]+)'
    $n = $Lines.Length
    if ($n -gt 0 -and $Lines[$n - 1] -eq '') { $n-- }
    $cur = $null
    $totalHunks = 0
    for ($i = 0; $i -lt $n; $i++) {
        $l = $Lines[$i]; if ($null -eq $l) { continue }
        if ($l.StartsWith('diff --git ', [StringComparison]::Ordinal)) {
            $cur = @{ Start = $i; End = $n; IdxA = -1; IdxB = -1; ARaw = $null; BRaw = $null
                      New = $false; Del = $false; Pre = $null; Post = $null; Hunks = 0
                      Unsupported = $null; Rel = $null }
            if ($secs.Count -gt 0) { $secs[$secs.Count - 1].End = $i }
            $secs.Add($cur)
            continue
        }
        if ($null -eq $cur) { continue }
        if ($l.StartsWith('@@', [StringComparison]::Ordinal)) {
            $m = $hunkRe.Match($l)
            if (-not $m.Success) { $errs.Add("line $($i+1): malformed hunk header"); continue }
            $ob = 1; if ($m.Groups[2].Success) { $ob = [int]$m.Groups[2].Value }
            $nb = 1; if ($m.Groups[4].Success) { $nb = [int]$m.Groups[4].Value }
            $o = 0; $nn = 0; $j = $i + 1
            while (($o -lt $ob -or $nn -lt $nb) -and $j -lt $n) {
                $s = $Lines[$j]
                if ($s.Length -eq 0)    { $o++; $nn++ }
                else {
                    $c = $s[0]
                    if     ($c -eq ' ')  { $o++; $nn++ }
                    elseif ($c -eq '-')  { $o++ }
                    elseif ($c -eq '+')  { $nn++ }
                    elseif ($c -eq '\')  { }
                    else { break }
                }
                $j++
            }
            while ($j -lt $n -and $Lines[$j].StartsWith('\', [StringComparison]::Ordinal)) { $j++ }
            if ($o -ne $ob -or $nn -ne $nb) {
                $errs.Add("line $($i+1): hunk says -$ob +$nb but body has -$o +$nn (truncated or corrupted)")
            }
            $cur.Hunks++; $totalHunks++
            $i = $j - 1
            continue
        }
        if ($cur.Hunks -eq 0) {
            if     ($l.StartsWith('new file mode', [StringComparison]::Ordinal))     { $cur.New = $true }
            elseif ($l.StartsWith('deleted file mode', [StringComparison]::Ordinal)) { $cur.Del = $true }
            elseif ($l.StartsWith('index ', [StringComparison]::Ordinal)) {
                $m = $idxRe.Match($l)
                if ($m.Success) { $cur.Pre = $m.Groups[1].Value; $cur.Post = $m.Groups[2].Value }
            }
            elseif ($l.StartsWith('--- ', [StringComparison]::Ordinal)) { $cur.ARaw = $l.Substring(4); $cur.IdxA = $i }
            elseif ($l.StartsWith('+++ ', [StringComparison]::Ordinal)) { $cur.BRaw = $l.Substring(4); $cur.IdxB = $i }
            elseif ($l -match '^(rename|copy) (from|to) |^similarity index') { $cur.Unsupported = 'rename/copy' }
            elseif ($l -match '^(Binary files|GIT binary patch)')           { $cur.Unsupported = 'binary' }
        }
    }
    return [pscustomobject]@{ Sections = $secs; Errors = $errs; Hunks = $totalHunks; LineCount = $n }
}

function Quote-IfNeeded([string]$p) {
    if ($p -match '[\s"\\]|[^\x20-\x7e]') { return '"' + $p.Replace('\', '\\').Replace('"', '\"') + '"' }
    return $p
}

function Convert-ToLF([string]$path) {
    $b = [IO.File]::ReadAllBytes($path)
    $t = $Latin1.GetString($b)
    if ($t.Contains("`r`n")) { [IO.File]::WriteAllBytes($path, $Latin1.GetBytes($t.Replace("`r`n", "`n"))); return $true }
    return $false
}

# --------------------------------------------------------------------------
# test one patch
# --------------------------------------------------------------------------
function Test-OnePatch {
    param([IO.FileInfo]$File, [string]$BaseDir, [string]$WorkRoot, [string]$ExportDir)

    $fail  = New-Object 'System.Collections.Generic.List[string]'
    $warn  = New-Object 'System.Collections.Generic.List[string]'
    $fmt   = New-Object 'System.Collections.Generic.List[string]'
    $res   = [ordered]@{ Name = $File.Name; Format = ''; Files = 0; Hunks = 0; Verdict = 'UNSOUND'; Fail = $fail; Warn = $warn }

    $pt = Get-PatchText $File.FullName
    if ($pt.Encoding -like 'UTF-16*') { $fmt.Add("$($pt.Encoding) (git cannot read it)") }
    elseif ($pt.Encoding -eq 'UTF-8+BOM') { $fmt.Add('UTF-8 BOM') }
    if ($pt.Crlf) { $fmt.Add('CRLF (git apply fails on LF sources)') }

    $L  = $pt.Text.Split([char]10)
    $ps = Read-PatchStructure $L
    $res.Files = $ps.Sections.Count
    $res.Hunks = $ps.Hunks
    if ($ps.Sections.Count -eq 0) { $fail.Add('no "diff --git" sections found'); $res.Format = ($fmt -join ', '); return [pscustomobject]$res }
    foreach ($e in ($ps.Errors | Select-Object -First 5)) { $fail.Add("structure: $e") }
    if ($ps.Errors.Count -gt 5) { $fail.Add("structure: ... and $($ps.Errors.Count - 5) more") }

    # resolve paths
    $seen = @{}
    $absSeen = $false; $wrapSeen = $false
    foreach ($s in $ps.Sections) {
        if (($s.ARaw -and $s.ARaw -match '[A-Za-z]:') -or ($s.BRaw -and $s.BRaw -match '[A-Za-z]:')) { $absSeen = $true }
        if (($s.ARaw -and $s.ARaw -match '_patch_(old|new)') -or ($s.BRaw -and $s.BRaw -match '_patch_(old|new)')) { $wrapSeen = $true }
        $s.Rel = Get-RelPath $s.ARaw $s.BRaw
        if (-not $s.Rel) {
            # empty new file / mode-only change: fall back to the diff --git line
            if ($L[$s.Start] -match '^diff --git "?a/(.+?)"? "?b/(.+?)"?\s*$') { $s.Rel = Get-RelPath ('a/' + $Matches[1]) ('b/' + $Matches[2]) }
        }
        if (-not $s.Rel) { $fail.Add("cannot determine file path near line $($s.Start + 1)"); continue }
        if ($seen.ContainsKey($s.Rel)) { $fail.Add("file listed twice: $($s.Rel)") }
        $seen[$s.Rel] = $true
        if ($s.Unsupported) { $fail.Add("$($s.Rel): $($s.Unsupported) sections are not supported by this checker") }
    }
    if ($absSeen)  { $fmt.Add('absolute Windows paths') }
    if ($wrapSeen) { $fmt.Add('_patch_old/_patch_new path prefix (needs -p2)') }
    $res.Format = ($fmt -join ', ')
    if ($fail.Count -gt 0 -and ($ps.Sections | Where-Object { -not $_.Rel }).Count -gt 0) { return [pscustomobject]$res }

    # build the cleaned patch (plain a/<rel> b/<rel>, UTF-8 bytes, LF)
    $sb = New-Object Text.StringBuilder ($pt.Text.Length + 4096)
    foreach ($s in $ps.Sections) {
        $q = Quote-IfNeeded $s.Rel
        for ($k = $s.Start; $k -lt $s.End; $k++) {
            if     ($k -eq $s.Start) { $line = "diff --git a/$q b/$q" }
            elseif ($k -eq $s.IdxA)  { if ($s.New) { $line = '--- /dev/null' } else { $line = "--- a/$q" } }
            elseif ($k -eq $s.IdxB)  { if ($s.Del) { $line = '+++ /dev/null' } else { $line = "+++ b/$q" } }
            else   { $line = $L[$k] }
            [void]$sb.Append($line).Append("`n")
        }
    }
    $cleanText = $sb.ToString()

    # temporary tree containing only the files this patch modifies/deletes
    $tree = Join-Path $WorkRoot ([IO.Path]::GetFileNameWithoutExtension($File.Name))
    [void][IO.Directory]::CreateDirectory($tree)
    $existing = New-Object 'System.Collections.Generic.List[string]'
    foreach ($s in $ps.Sections) {
        if (-not $s.Rel) { continue }
        $src = Join-Path $BaseDir ($s.Rel.Replace('/', [IO.Path]::DirectorySeparatorChar))
        if ($s.New) {
            if (Test-Path -LiteralPath $src) { $fail.Add("$($s.Rel): patch adds this file but it already exists in your folder") }
            continue
        }
        if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { $fail.Add("$($s.Rel): file to modify is missing from your folder"); continue }
        $dst = Join-Path $tree ($s.Rel.Replace('/', [IO.Path]::DirectorySeparatorChar))
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
        [IO.File]::Copy($src, $dst, $true)
        $existing.Add($s.Rel)
    }

    # base check: pre-image hashes
    $lfNormalised = 0
    $preSecs = @($ps.Sections | Where-Object { $_.Rel -and -not $_.New -and $existing.Contains($_.Rel) })
    if ($preSecs.Count -gt 0) {
        $h = Get-BlobHashes $tree @($preSecs | ForEach-Object { $_.Rel })
        $mism = @($preSecs | Where-Object { $_.Pre -and -not $h[$_.Rel].StartsWith($_.Pre.ToLower(), [StringComparison]::Ordinal) })
        if ($mism.Count -gt 0) {
            foreach ($s in $mism) {   # maybe the folder just has CRLF where the patch was made from LF
                $p = Join-Path $tree ($s.Rel.Replace('/', [IO.Path]::DirectorySeparatorChar))
                if (Convert-ToLF $p) { $lfNormalised++ }
            }
            $h2 = Get-BlobHashes $tree @($mism | ForEach-Object { $_.Rel })
            $still = @($mism | Where-Object { -not $h2[$_.Rel].StartsWith($_.Pre.ToLower(), [StringComparison]::Ordinal) })
            if ($lfNormalised -gt 0 -and $still.Count -lt $mism.Count) {
                $warn.Add("$($mism.Count - $still.Count) of your files have CRLF line endings; checked after converting to LF (use  git apply --ignore-whitespace  or autocrlf)")
            }
            foreach ($s in ($still | Select-Object -First 5)) { $fail.Add("$($s.Rel): your copy is not the file this patch was made from (pre-image hash $($s.Pre) != $($h2[$s.Rel].Substring(0,7)))") }
            if ($still.Count -gt 5) { $fail.Add("... and $($still.Count - 5) more files differ from the patch's base") }
        }
    }

    # git apply on the temporary tree
    $cleanPath = Join-Path $WorkRoot ($File.Name + '.clean.patch')
    [IO.File]::WriteAllBytes($cleanPath, $Latin1.GetBytes($cleanText))
    $ap = Invoke-Git -GitArgs @('-c','core.autocrlf=false','-c','core.safecrlf=false','-C',$tree,'apply','--whitespace=nowarn',$cleanPath)
    $applied = ($ap.Code -eq 0)
    if (-not $applied) {
        $errLines = @($ap.Out | Where-Object { $_ -match '^error:' })
        if ($errLines.Count -eq 0) { $errLines = @($ap.Out) }
        foreach ($e in ($errLines | Select-Object -First 6)) { $fail.Add("git apply: $e") }
        if ($errLines.Count -gt 6) { $fail.Add("git apply: ... and $($errLines.Count - 6) more errors") }
    }

    # post-image check
    $unverified = 0
    if ($applied) {
        $postSecs = @($ps.Sections | Where-Object { $_.Rel -and -not $_.Del })
        if ($postSecs.Count -gt 0) {
            $h = Get-BlobHashes $tree @($postSecs | ForEach-Object { $_.Rel })
            $bad = New-Object 'System.Collections.Generic.List[string]'
            foreach ($s in $postSecs) {
                if (-not $s.Post) { $unverified++; continue }
                if (-not $h[$s.Rel].StartsWith($s.Post.ToLower(), [StringComparison]::Ordinal)) { $bad.Add($s.Rel) }
            }
            foreach ($b in ($bad | Select-Object -First 6)) { $fail.Add("result of patching $b does not match the hash recorded in the patch (content was altered/mangled)") }
            if ($bad.Count -gt 6) { $fail.Add("... and $($bad.Count - 6) more patched files do not match their recorded hash") }
        }
        foreach ($s in ($ps.Sections | Where-Object { $_.Rel -and $_.Del })) {
            if (Test-Path -LiteralPath (Join-Path $tree ($s.Rel.Replace('/', [IO.Path]::DirectorySeparatorChar)))) { $fail.Add("$($s.Rel) was not deleted") }
        }
    }
    if ($unverified -gt 0) { $warn.Add("$unverified file(s) have no usable index hash, so their result could not be verified") }

    if ($fail.Count -eq 0) {
        if ($fmt.Count -gt 0) { $res.Verdict = 'SOUND*' } else { $res.Verdict = 'SOUND' }
        if ($ExportDir) {
            [void][IO.Directory]::CreateDirectory($ExportDir)
            Copy-Item -LiteralPath $cleanPath -Destination (Join-Path $ExportDir $File.Name) -Force
        }
    }
    return [pscustomobject]$res
}

# --------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'git was not found on PATH (install Git for Windows).' }
if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { throw "Folder not found: $Folder" }
$patches = @(Get-ChildItem -LiteralPath $PatchDir -Filter $Filter -File | Sort-Object Name)
if ($patches.Count -eq 0) { throw "No '$Filter' files in $PatchDir" }

$work = Join-Path ([IO.Path]::GetTempPath()) ('patchcheck_' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
$oldCeil = $env:GIT_CEILING_DIRECTORIES
$env:GIT_CEILING_DIRECTORIES = $work          # stop git from discovering some outer repository
$results = @()
try {
    Write-Host "Base folder : $Folder"
    Write-Host "Patches in  : $PatchDir  ($($patches.Count) files)"
    Write-Host ''
    foreach ($p in $patches) {
        Write-Host ("Checking {0} ..." -f $p.Name) -NoNewline
        try   { $r = Test-OnePatch -File $p -BaseDir $Folder -WorkRoot $work -ExportDir $ExportClean }
        catch { $r = [pscustomobject]@{ Name = $p.Name; Format = ''; Files = 0; Hunks = 0; Verdict = 'ERROR'
                                         Fail = @("checker error: $($_.Exception.Message)"); Warn = @() } }
        $results += $r
        $color = 'Green'; if ($r.Verdict -like 'UNSOUND' -or $r.Verdict -eq 'ERROR') { $color = 'Red' }
        Write-Host (" {0}" -f $r.Verdict) -ForegroundColor $color
    }
} finally {
    $env:GIT_CEILING_DIRECTORIES = $oldCeil
    if (-not $oldCeil) { Remove-Item Env:\GIT_CEILING_DIRECTORIES -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
$results | Format-Table @{n='Patch';e={$_.Name}}, @{n='Files';e={$_.Files}}, @{n='Hunks';e={$_.Hunks}}, @{n='Verdict';e={$_.Verdict}}, @{n='Format issues';e={$_.Format}} -AutoSize -Wrap

foreach ($r in $results) {
    if (@($r.Fail).Count -eq 0 -and @($r.Warn).Count -eq 0) { continue }
    Write-Host $r.Name -ForegroundColor Yellow
    foreach ($f in @($r.Fail)) { Write-Host "   FAIL  $f" -ForegroundColor Red }
    foreach ($w in @($r.Warn)) { Write-Host "   note  $w" -ForegroundColor DarkYellow }
}

$bad = @($results | Where-Object { $_.Verdict -eq 'UNSOUND' -or $_.Verdict -eq 'ERROR' })
Write-Host ''
Write-Host ("{0} of {1} patches are SOUND for {2}" -f ($results.Count - $bad.Count), $results.Count, $Folder)
Write-Host 'SOUND* = sound, but only after repairing the file format (it will not apply as-is).'
if ($ExportClean) { Write-Host "Repaired copies of the SOUND patches were written to: $ExportClean   (apply with: git -C <folder> apply <file>)" }
if ($bad.Count -gt 0) { exit 1 } else { exit 0 }