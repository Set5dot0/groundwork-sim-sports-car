#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Install', 'Remove')]
    [string]$Action,
    [string]$GameFolder
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
. (Join-Path $PSScriptRoot 'CoupePatch.ps1')
. (Join-Path $PSScriptRoot 'VehicleAssets.ps1')

$packageId = 'SetAName.OrangeRoadCoupe.Campaign'
$expectedSupport = @(
    'Sound/OrangeCoupeAudio.exe', 'Sound/Audio/engine_start.wav', 'Sound/Audio/engine_idle.wav',
    'Sound/Audio/engine_mid.wav', 'Sound/Audio/engine_high.wav', 'Sound/Audio/gear_shift.wav',
    'Sound/Audio/tire_roll.wav'
)
function Assert-Plain([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw ('This mod path is a link or reparse point: ' + $Path)
    }
}
function Get-SupportPath([string]$Root, [string]$Name) {
    if ($Name -cnotin $expectedSupport) { throw ('Unexpected sound file name: ' + $Name) }
    $path = $Root
    foreach ($piece in $Name.Split('/')) {
        $path = Join-Path $path $piece
        if (Test-Path -LiteralPath $path) { Assert-Plain $path }
    }
    return $path
}
function Test-SupportData([object[]]$Files) {
    if ($Files.Count -ne $expectedSupport.Count) { throw 'The campaign package is missing a required sound file.' }
    foreach ($entry in $Files) {
        if ($entry.file -cnotin $expectedSupport -or $entry.sha256 -cnotmatch '^[a-f0-9]{64}$') {
            throw 'The campaign sound manifest is invalid.'
        }
    }
    foreach ($name in $expectedSupport) {
        if (@($Files | Where-Object { $_.file -ceq $name }).Count -ne 1) { throw ('Missing or duplicate sound file: ' + $name) }
    }
}
function Select-GameDirectory {
    Add-Type -AssemblyName System.Windows.Forms
    $picker = New-Object System.Windows.Forms.OpenFileDialog
    try {
        $picker.Title = 'Select game.exe in your Groundwork Simulator Steam installation'
        $picker.Filter = 'Groundwork Simulator (game.exe)|game.exe'
        if ($picker.ShowDialog() -ne 'OK') { return $null }
        return [IO.Path]::GetDirectoryName($picker.FileName)
    }
    finally { $picker.Dispose() }
}
function Assert-GameClosed([string]$Path) {
    foreach ($process in @(Get-Process -Name 'game' -ErrorAction SilentlyContinue)) {
        $running = $null
        try { $running = $process.Path } catch {}
        if ($running -and $running.Equals($Path, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Close Groundwork Simulator, then run this command again.'
        }
    }
}
function Copy-Verified([string]$From, [string]$To, [string]$Hash) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    [IO.File]::Copy($From, $To, $false)
    if ((Get-PathHash $To) -ne $Hash) { throw ('Copy failed verification: ' + $To) }
}
function New-LocalTemp([string]$Dir) {
    return Join-Path $Dir ('.orange-coupe-' + [guid]::NewGuid().ToString('N') + '.tmp')
}
function Set-VerifiedExecutable([string]$Candidate, [string]$CandidateHash, [string]$BeforeHash) {
    Assert-GameClosed $game
    if ((Get-PathHash $Candidate) -ne $CandidateHash -or (Get-PathHash $game) -ne $BeforeHash) {
        throw 'The game changed while the installer was working. Close the game and retry.'
    }
    $displaced = New-LocalTemp $support
    # Preserve the exact version present at the instant of replacement. If Steam
    # updated it concurrently, recover the update while our own bytes are live.
    [IO.File]::Replace($Candidate, $game, $displaced)
    if ((Get-PathHash $displaced) -ne $BeforeHash) {
        if ((Get-PathHash $game) -eq $CandidateHash) {
            [IO.File]::Replace($displaced, $game, [System.Management.Automation.Language.NullString]::Value)
            throw 'The game changed during installation. Its concurrent update was restored.'
        }
        throw ('Another application changed the game. The displaced executable has been preserved at ' + $displaced)
    }
    if ((Get-PathHash $game) -ne $CandidateHash) {
        throw ('The game changed immediately after replacement. Its prior executable is also preserved at ' + $displaced)
    }
    [IO.File]::Delete($displaced)
}
function Read-InstallState {
    Assert-Plain $support
    if (!(Test-Path -LiteralPath $receipt -PathType Leaf)) {
        throw ('The folder ' + $support + ' already exists without a campaign install record. Its contents were preserved.')
    }
    Assert-Plain $receipt
    $state = [IO.File]::ReadAllText($receipt) | ConvertFrom-Json
    if ($state.product -cne $packageId -or $state.format -ne 1 -or
        $state.outputSha256 -cnotmatch '^[a-f0-9]{64}$' -or $state.inputSha256 -cnotmatch '^[a-f0-9]{64}$') {
        throw 'The installed campaign record is invalid.'
    }
    Test-SupportData @($state.supportFiles)
    return $state
}
function Get-StateVariant([object]$State) {
    $known = @($spec.variants) + @($spec.legacyVariants)
    $match = @($known | Where-Object {
        $_.inputSha256 -eq $State.inputSha256 -and
        $State.outputSha256 -in @($_.outputSha256, $_.previousOutputSha256)
    })
    if ($match.Count -ne 1) {
        throw 'This installation belongs to another release. Use its matching removal command first.'
    }
    foreach ($file in @($State.supportFiles)) {
        if (!(@($spec.supportFiles | Where-Object { $_.file -ceq $file.file -and $_.sha256 -ceq $file.sha256 }).Count -eq 1)) {
            throw 'The installed sound manifest belongs to a different campaign release.'
        }
    }
    return $match[0]
}
function Update-InstallReceipt([object]$State, [object]$Variant) {
    if ($State.outputSha256 -eq $Variant.outputSha256) { return }
    $State.outputSha256 = $Variant.outputSha256
    $temp = New-LocalTemp $support
    try {
        [IO.File]::WriteAllText($temp, ($State | ConvertTo-Json -Depth 5))
        [IO.File]::Replace($temp, $receipt, [System.Management.Automation.Language.NullString]::Value)
    }
    finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
function Test-OrRepairSupport([object[]]$Files) {
    foreach ($entry in $Files) {
        $target = Get-SupportPath $support $entry.file
        if (![IO.File]::Exists($target)) {
            $source = Get-SupportPath $PSScriptRoot $entry.file
            $tmp = New-LocalTemp $support
            try {
                Copy-Verified $source $tmp $entry.sha256
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
                [IO.File]::Move($tmp, $target)
            }
            finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
        }
        if ((Get-PathHash $target) -ne $entry.sha256) {
            throw ('A sound file was changed: ' + $target + '. To restore it, move the changed file elsewhere and run Install again.')
        }
    }
}
function Test-LauncherCoupe([string]$LauncherFolder, [string]$GameHash) {
    $ownership = Join-Path $LauncherFolder 'ownership.json'
    if (!(Test-Path -LiteralPath $ownership)) { return $false }
    Assert-Plain $ownership
    try {
        $entry = [IO.File]::ReadAllText($ownership) | ConvertFrom-Json
        if ($entry.version -ne 1 -or $entry.gameSha256 -cnotmatch '^[a-f0-9]{64}$' -or
            $entry.usesCoupe -isnot [bool]) {
            throw 'Invalid launcher ownership record.'
        }
        return $entry.usesCoupe -and $entry.gameSha256 -ceq $GameHash
    }
    catch { throw 'The Mod Launcher install record could not be verified. Existing files were preserved.' }
}
function Remove-EmptyFolder([string]$Path) {
    if ([IO.Directory]::Exists($Path)) {
        Assert-Plain $Path
        if (@([IO.Directory]::EnumerateFileSystemEntries($Path)).Count -eq 0) {
            [IO.Directory]::Delete($Path, $false)
        }
    }
}

$mutex = $null
$launcherLock = $null
$held = $false
$stage = $null
$candidate = $null
try {
    if (!$GameFolder) { $GameFolder = Select-GameDirectory }
    if (!$GameFolder) { return }
    $folder = Get-Item -LiteralPath $GameFolder -Force
    if ($folder -isnot [IO.DirectoryInfo]) { throw 'Select the folder containing the installed game.exe.' }
    $game = Join-Path $folder.FullName 'game.exe'
    if (![IO.File]::Exists($game)) { throw 'Select the Groundwork Simulator folder containing game.exe.' }
    Assert-Plain $game
    $support = Join-Path $folder.FullName 'Orange_Road_Coupe'
    $receipt = Join-Path $support 'install.json'
    $backup = Join-Path $support 'game.before-coupe.bak'
    $mutexName = 'SetAName_OrangeRoadCoupe_' + (Get-ByteHash ([Text.Encoding]::UTF8.GetBytes($folder.FullName.ToUpperInvariant())))
    $mutex = New-Object Threading.Mutex($false, $mutexName)
    try { $held = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held = $true }
    if (!$held) { throw 'Another coupe installation or removal is already running for this game.' }
    $launcherFolder = Join-Path $folder.FullName '.groundwork-mod-launcher'
    [void][IO.Directory]::CreateDirectory($launcherFolder)
    Assert-Plain $launcherFolder
    $launcherLockPath = Join-Path $launcherFolder 'lock'
    if (Test-Path -LiteralPath $launcherLockPath) { Assert-Plain $launcherLockPath }
    try { $launcherLock = [IO.File]::Open($launcherLockPath, 'OpenOrCreate', 'ReadWrite', 'None') }
    catch { throw ('Could not lock the game folder for installation: ' + $_.Exception.Message) }
    if (Test-Path -LiteralPath (Join-Path $launcherFolder 'pending')) {
        throw 'Finish recovery in the Mod Launcher before using the standalone installer.'
    }
    $spec = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Campaign_Patch_Data.json')) | ConvertFrom-Json
    Test-SupportData @($spec.supportFiles)
    $state = $null
    $stateVariant = $null
    $orphanSupport = $false
    if (Test-Path -LiteralPath $support) {
        Assert-Plain $support
        if (!(Test-Path -LiteralPath $support -PathType Container)) {
            throw ('The Orange Lambo support path is occupied by a file: ' + $support)
        }
        if (Test-Path -LiteralPath $receipt) {
            $state = Read-InstallState
            $stateVariant = Get-StateVariant $state
        } else {
            $orphanSupport = $true
        }
    }
    if ($Action -eq 'Remove' -and !$state) {
        if ($orphanSupport) {
            Write-Host 'No standalone campaign install is recorded. Existing Orange Lambo files were preserved.'
        } else {
            Write-Host 'The campaign coupe is already removed.'
        }
        return
    }
    $current = Get-PathHash $game
    $launcherUsesCoupe = Test-LauncherCoupe $launcherFolder $current

    if ($Action -eq 'Remove') {
        Assert-GameClosed $game
        if (Test-Path -LiteralPath $backup) { Assert-Plain $backup }
        if (!$launcherUsesCoupe) {
            if ($current -in @($stateVariant.outputSha256, $stateVariant.previousOutputSha256)) {
                if (![IO.File]::Exists($backup) -or (Get-PathHash $backup) -ne $state.inputSha256) {
                    throw 'The original executable backup is missing or modified. The game and installed support were preserved.'
                }
                $candidate = New-LocalTemp $support
                Copy-Verified $backup $candidate $state.inputSha256
                Set-VerifiedExecutable $candidate $state.inputSha256 $current
            } elseif ($current -ne $state.inputSha256 -and $current -notin @($spec.variants.inputSha256)) {
                throw 'Another mod or game build is active. The standalone install and its sound files were preserved. Restore a supported game executable before removing.'
            }
            foreach ($entry in @($state.supportFiles)) {
                $target = Get-SupportPath $support $entry.file
                if ([IO.File]::Exists($target)) {
                    if ((Get-PathHash $target) -eq $entry.sha256) { [IO.File]::Delete($target) }
                    else { Write-Host ('Keeping changed file: ' + $target) }
                }
            }
        }
        if ([IO.File]::Exists($backup)) {
            if ((Get-PathHash $backup) -eq $state.inputSha256) { [IO.File]::Delete($backup) }
            else { Write-Host ('Keeping changed backup: ' + $backup) }
        }
        [IO.File]::Delete($receipt)
        if ($launcherUsesCoupe) {
            Write-Host 'Standalone install removed. The Mod Launcher still manages Orange Lambo and its sound files.'
        } else {
            Remove-EmptyFolder (Join-Path $support 'Sound/Audio')
            Remove-EmptyFolder (Join-Path $support 'Sound')
            Remove-EmptyFolder $support
            Write-Host 'Campaign coupe removed. Your save files were left in place.'
        }
        return
    }

    if ($launcherUsesCoupe) {
        throw 'Orange Lambo is active through the Mod Launcher. Apply a selection without Orange Lambo before using the standalone installer.'
    }
    if (![IO.File]::Exists((Join-Path $folder.FullName 'assets.pak'))) {
        throw 'Select the Groundwork Simulator installation containing game.exe and assets.pak.'
    }
    if ($state) {
        if ($stateVariant.kind -notin @('original','stock','menu-selector') -or
            $stateVariant.inputSha256 -notin @($spec.variants.inputSha256)) {
            throw "Run Remove_Coupe.cmd from this ZIP to clear the previous game build, then run Install_Coupe.cmd again."
        }
        if ($current -notin @($state.inputSha256, $stateVariant.outputSha256, $stateVariant.previousOutputSha256)) {
            throw 'Steam or another mod changed game.exe. This installer will not replace that build. Use the release matching the installed game.'
        }
        Assert-Plain $backup
        if ((Get-PathHash $backup) -ne $state.inputSha256) { throw 'The original executable backup was modified.' }
        Test-OrRepairSupport @($state.supportFiles)
        if ($current -eq $stateVariant.outputSha256) {
            Update-InstallReceipt $state $stateVariant
            Write-Host 'Orange Lambo already installed. Launch Groundwork normally in Steam.'
            return
        }
        $variant = $stateVariant
    } else {
        $variants = @($spec.variants | Where-Object { $_.inputSha256 -eq $current })
        if ($variants.Count -ne 1 -or $variants[0].kind -notin @('original','stock','menu-selector')) {
            if ($orphanSupport) {
                throw ('The existing Orange Lambo folder was preserved. Restore Groundwork ' + $spec.gameVersion + ' before installing. If you used the Mod Launcher, click Play Vanilla, close the game, and retry.')
            }
            throw ('Unsupported game.exe. This campaign installer supports Groundwork ' + $spec.gameVersion + ' stock and its verified Menu Map Selector build. Choose your Steam installation. Other versions and executable mods were left alone.')
        }
        $variant = $variants[0]
    }
    Assert-GameClosed $game
    if (!$state) {
        $stage = Join-Path $folder.FullName ('.orange-coupe-stage-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($stage)
        foreach ($entry in @($spec.supportFiles)) {
            $from = Get-SupportPath $PSScriptRoot $entry.file
            Copy-Verified $from (Join-Path $stage $entry.file) $entry.sha256
        }
        Copy-Verified $game (Join-Path $stage 'game.before-coupe.bak') $current
        $receiptData = [ordered]@{product=$packageId; format=1; inputSha256=$current; outputSha256=$variant.outputSha256; supportFiles=@($spec.supportFiles)}
        [IO.File]::WriteAllText((Join-Path $stage 'install.json'),($receiptData | ConvertTo-Json -Depth 5))
        $candidate = New-LocalTemp $stage
        Write-CampaignExecutable $game $candidate $spec $variant $PSScriptRoot
        $candidateName = [IO.Path]::GetFileName($candidate)
        $priorSupport = $null
        if ($orphanSupport) {
            Assert-GameClosed $game
            if ((Get-PathHash $game) -ne $current -or (Test-Path -LiteralPath $receipt)) {
                throw 'The game or Orange Lambo installation changed while setup was working. Close the game and retry.'
            }
            Assert-Plain $support
            $priorSupport = Join-Path $folder.FullName ('Orange_Road_Coupe.backup-' + [guid]::NewGuid().ToString('N'))
            [IO.Directory]::Move($support, $priorSupport)
        }
        try {
            [IO.Directory]::Move($stage, $support)
        }
        catch {
            if ($priorSupport) {
                if (!(Test-Path -LiteralPath $support)) {
                    try {
                        [IO.Directory]::Move($priorSupport, $support)
                        $priorSupport = $null
                    }
                    catch { Write-Host ('Could not restore the previous Orange Lambo folder: ' + $_.Exception.Message) }
                }
                if ($priorSupport) { Write-Host ('Previous Orange Lambo folder is at ' + $priorSupport) }
            }
            throw
        }
        if ($priorSupport) { Write-Host ('Previous Orange Lambo folder backed up to ' + $priorSupport) }
        $candidate = Join-Path $support $candidateName
        $stage = $null
    }
    else {
        $candidate = New-LocalTemp $support
        Write-CampaignExecutable $backup $candidate $spec $variant $PSScriptRoot
    }
    Set-VerifiedExecutable $candidate $variant.outputSha256 $current
    if ($state) { Update-InstallReceipt $state $variant }
    Write-Host 'Orange Lambo installed. Open Groundwork normally from Steam and use Machine Dealer on your usual map.'
}
catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
finally {
    if ($candidate -and [IO.File]::Exists($candidate)) { [IO.File]::Delete($candidate) }
    if ($stage -and [IO.Directory]::Exists($stage)) { [IO.Directory]::Delete($stage, $true) }
    if ($launcherLock) { $launcherLock.Dispose() }
    if ($held) { $mutex.ReleaseMutex() }
    if ($mutex) { $mutex.Dispose() }
}
