function Get-VehicleModelBytes {
    param([object]$Spec, [string]$Root)
    if ($Spec.assets) { $assets = @($Spec.assets) }
    elseif ($Spec.assetFile) {
        $assets = @([pscustomobject]@{ assetFile = $Spec.assetFile; assetPath = $Spec.assetPath; assetSha256 = $Spec.assetSha256 })
    }
    else { return }
    $names = @{}
    foreach ($asset in $assets) {
        $name = [string]$asset.assetFile
        $path = [string]$asset.assetPath
        $hash = [string]$asset.assetSha256
        $knownAsset = ($name -ceq 'Orange_Road_Coupe_PU44.glb' -and
                       $path -ceq 'models/map/quarry/orange-road-coupe-pu44.glb') -or
                      ($name -ceq 'Orange_Road_Coupe_Store_Card.png' -and
                       $path -ceq 'ui/store-cards/orange-road-coupe.png')
        if (!$knownAsset -or $hash -notmatch '^[a-fA-F0-9]{64}$' -or $names.ContainsKey($path)) {
            throw 'Patch data contains an invalid or duplicate vehicle asset.'
        }
        $names[$path] = $true
        $bytes = [IO.File]::ReadAllBytes((Join-Path $Root $name))
        if (-not $bytes.Length -or (Get-ByteHash $bytes) -ne $hash) {
            throw ('The bundled vehicle asset failed verification: ' + $name)
        }
        [pscustomobject]@{ Bytes = $bytes; Spec = $asset }
    }
}

function Get-VehicleModelParts {
    param([object]$Variant, [int]$Count)
    if ($Variant.modelParts) { $parts = @($Variant.modelParts | Sort-Object { [long]$_.offsetInPayload }) }
    elseif ($Count -eq 1 -and $null -ne $Variant.modelOffsetInPayload) {
        $parts = @([pscustomobject]@{ assetIndex = 0; offsetInPayload = $Variant.modelOffsetInPayload })
    }
    elseif ($Count -eq 0) { return }
    else { throw 'Patch data does not locate every vehicle asset.' }
    if ($parts.Count -ne $Count) { throw 'Patch model count failed verification.' }
    $indices = @{}
    foreach ($part in $parts) {
        $index = [int]$part.assetIndex
        if ($index -lt 0 -or $index -ge $Count -or $indices.ContainsKey($index)) {
            throw 'Patch data contains an invalid model index.'
        }
        $indices[$index] = $true
        $part
    }
}

function New-VehiclePayload {
    param([object]$Spec, [object]$Variant, [string]$Root)
    $models = @(Get-VehicleModelBytes $Spec $Root)
    $parts = @(Get-VehicleModelParts $Variant $models.Count)
    $tail = Convert-Hex $Variant.append
    [long]$size = $tail.LongLength
    foreach ($model in $models) { $size += $model.Bytes.LongLength }
    if ($size -gt [int]::MaxValue) { throw 'The vehicle payload is too large.' }
    $payload = New-Object byte[] ([int]$size)
    [long]$written = 0
    [long]$consumed = 0
    foreach ($part in $parts) {
        [long]$offset = $part.offsetInPayload
        $model = $models[[int]$part.assetIndex].Bytes
        $gap = $offset - $written
        if ($gap -lt 0 -or $gap -gt $tail.LongLength - $consumed -or
            $offset -gt $size - $model.LongLength) { throw 'Patch model bounds failed verification.' }
        [Array]::Copy($tail, $consumed, $payload, $written, $gap)
        [Array]::Copy($model, 0, $payload, $offset, $model.LongLength)
        $consumed += $gap
        $written = $offset + $model.LongLength
    }
    [Array]::Copy($tail, $consumed, $payload, $written, $tail.LongLength - $consumed)
    return ,$payload
}
