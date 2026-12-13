# Copies the few Halo Online resources the Halo 3 port's Forge additions need (the Power Mauler's and the Anvil
# Chopper's models and textures, the power variants' gold textures) out of ElDewrito's resource files into one small
# file, ho_resources_extract.bin. Put this script in ElDewrito's "maps" folder (next to resources.dat and
# textures.dat) and run it from PowerShell:
#     powershell -ExecutionPolicy Bypass -File .\extract_ho_resources.ps1
# It only reads those files; it writes ho_resources_extract.bin next to itself.
$ErrorActionPreference = 'Stop'
$need = [ordered]@{ 'resources' = @(56, 280, 281); 'textures' = @(32, 305, 309, 310, 378, 410, 411, 412, 413, 414, 415, 416, 417, 418, 419, 420, 421, 422, 465, 466, 1394, 1395, 1396, 1528, 1529, 1530, 1531, 1532, 1533, 1534, 1535, 1536, 1537, 5290, 5291, 5292, 5343, 5380) }
$ids = @{ 'resources' = 0; 'textures' = 1; 'textures_b' = 2; 'resources_b' = 3 }
$total = 0; foreach ($k in $need.Keys) { $total += $need[$k].Count }
$outPath = Join-Path $PSScriptRoot 'ho_resources_extract.bin'
$out = [IO.File]::Create($outPath)
$w = New-Object IO.BinaryWriter($out)
$w.Write([Text.Encoding]::ASCII.GetBytes('HOEX'))
$w.Write([int]$total)
foreach ($name in $need.Keys) {
    $path = Join-Path $PSScriptRoot "$name.dat"
    if (-not (Test-Path $path)) { $w.Close(); Remove-Item $outPath; throw "$name.dat is not next to this script" }
    $fs = [IO.File]::OpenRead($path)
    $r = New-Object IO.BinaryReader($fs)
    [void]$r.ReadInt32(); $table = [long]$r.ReadUInt32(); $count = $r.ReadInt32()
    $fs.Position = $table
    $offs = New-Object 'long[]' $count
    for ($i = 0; $i -lt $count; $i++) { $offs[$i] = [long]$r.ReadUInt32() }
    $valid = [long[]]($offs | Where-Object { $_ -ne [uint32]::MaxValue } | Sort-Object -Unique)
    foreach ($idx in $need[$name]) {
        $o = $offs[$idx]
        if ($o -eq [uint32]::MaxValue) { $w.Write([byte]$ids[$name]); $w.Write([int]$idx); $w.Write([int]0); continue }
        $end = $table
        foreach ($v in $valid) { if ($v -gt $o) { $end = $v; break } }
        $fs.Position = $o
        $bytes = $r.ReadBytes([int]($end - $o))
        $w.Write([byte]$ids[$name]); $w.Write([int]$idx); $w.Write([int]$bytes.Length); $w.Write($bytes)
    }
    $r.Close()
    Write-Host "$name.dat: $($need[$name].Count) resources"
}
$w.Close()
Write-Host "Wrote $outPath ($([math]::Round((Get-Item $outPath).Length / 1MB, 1)) MB)"
