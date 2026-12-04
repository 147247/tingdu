$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$owner = '147247'
$repo  = 'tingdu'
$root  = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host '============================================'
Write-Host '  听读 - 开源发布到 GitHub'
Write-Host '============================================'
Write-Host ''

# 1) 读取 GitHub Desktop 已保存的登录令牌（按精确 target 名，不显示明文）
$token = $null
$credTargets = @(
    'GitHub - https://api.github.com/147247',
    'git:https://api.github.com',
    'git:https://github.com'
)

# 方法A：Windows 凭据 API 精确读取（最可靠）
try {
    $src = @'
using System;
using System.Runtime.InteropServices;
public class CredMan2 {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct CREDENTIAL {
    public uint Flags; public uint Type; public string TargetName; public string Comment;
    public System.Runtime.InteropServices.ComTypes.FILETIME LastWritten;
    public uint CredentialBlobSize; public IntPtr CredentialBlob;
    public uint Persist; public uint AttributeCount; public IntPtr Attributes;
    public string TargetAlias; public string UserName;
  }
  [DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  public static extern bool CredRead(string target, uint type, uint flags, out IntPtr cred);
  [DllImport("advapi32.dll")] public static extern void CredFree(IntPtr cred);
}
'@
    Add-Type -TypeDefinition $src -Language CSharp -ErrorAction Stop
    foreach ($t in $credTargets) {
        $ptr = [IntPtr]::Zero
        if ([CredMan2]::CredRead($t, 1, 0, [ref]$ptr)) {
            $c = [Runtime.InteropServices.Marshal]::PtrToStructure($ptr, [type][CredMan2+CREDENTIAL])
            $bytes = New-Object byte[] $c.CredentialBlobSize
            [Runtime.InteropServices.Marshal]::Copy($c.CredentialBlob, $bytes, 0, $bytes.Length)
            $secret = [Text.Encoding]::UTF8.GetString($bytes)
            if (-not $secret.StartsWith('ghu_') -and -not $secret.StartsWith('gho_') -and -not $secret.StartsWith('ghp_') -and -not $secret.StartsWith('github_pat_')) {
                $secret = [Text.Encoding]::Unicode.GetString($bytes)
            }
            [CredMan2]::CredFree($ptr)
            if ($secret -and $secret.Length -gt 10) { $token = $secret; break }
        }
    }
} catch { }

# 方法B：git credential fill（GCM/manager）
if (-not $token) {
    try {
        $gitExe = 'D:\GitHub\GitHubDesktop-中文版\resources\app\git\cmd\git.exe'
        if (-not (Test-Path $gitExe)) { $gitExe = 'C:\Program Files\Git\cmd\git.exe' }
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $gitExe
        $psi.Arguments = 'credential fill'
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.UseShellExecute = $false
        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $psi
        $proc.Start() | Out-Null
        $proc.StandardInput.Write("protocol=https`nhost=api.github.com`nusername=147247`n`n")
        $proc.StandardInput.Close()
        $credOut = $proc.StandardOutput.ReadToEnd()
        $proc.WaitForExit()
        foreach ($line in ($credOut -split "`r?`n")) {
            if ($line.StartsWith('password=')) { $token = $line.Substring(9) }
        }
    } catch { }
}

if (-not $token) {
    Write-Host ''
    Write-Host '未能自动读取登录态。请用下面的方法（30 秒）：'
    Write-Host '  1. 打开 https://github.com/settings/tokens'
    Write-Host '  2. 点 Generate new token (classic)，勾选 repo 权限，生成后复制'
    Write-Host '  3. 重新双击本脚本，粘贴令牌'
    $token = Read-Host '请粘贴 GitHub 令牌'
}
if (-not $token) { Write-Host 'ERROR: 无令牌，退出'; exit 1 }
Write-Host 'OK  已获取 GitHub 登录态（令牌不显示）'

$headers = @{
    'Authorization'       = "Bearer $token"
    'Accept'              = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
    'User-Agent'          = 'tingdu-publish'
}

# 2) 建仓（公开）
$body = '{"name":"tingdu","description":"听读 - 中英双语逐句对照学习网站","private":false,"auto_init":false}'
try {
    Invoke-RestMethod -Method Post -Uri 'https://api.github.com/user/repos' -Headers $headers -Body $body -ContentType 'application/json' | Out-Null
    Write-Host 'OK  公开仓库已创建'
} catch {
    $code = $null
    if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
    if ($code -eq 422) {
        Write-Host 'OK  仓库已存在，继续上传'
    } else {
        Write-Host "ERROR 建仓失败 ($code): $($_.Exception.Message)"
        exit 1
    }
}

# 3) 逐文件上传（走 api.github.com，不需要 git push）
$skipDirs = @('.git', '_原始工程', '_旧版备份', 'node_modules', '.wrangler')
$items = Get-ChildItem -Path $root -Recurse -File | Where-Object {
    $rel = $_.FullName.Substring($root.Length + 1)
    $parts = $rel -split '[\\/]'
    $skip = $false
    foreach ($p in $parts) { if ($skipDirs -contains $p) { $skip = $true; break } }
    -not $skip
}

Write-Host "上传 $($items.Count) 个文件..."
foreach ($f in $items) {
    $rel = $f.FullName.Substring($root.Length + 1)
    $apiPath = ($rel -split '[\\/]' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
    $payload = @{ message = '初始提交：听读网站开源'; content = $b64 } | ConvertTo-Json -Compress
    try {
        Invoke-RestMethod -Method Put -Uri "https://api.github.com/repos/$owner/$repo/contents/$apiPath" -Headers $headers -Body $payload -ContentType 'application/json' | Out-Null
        Write-Host "  OK  $rel"
    } catch {
        Write-Host "  FAIL $rel - $($_.Exception.Message)"
    }
}

Write-Host ''
Write-Host '============================================'
Write-Host '  完成！仓库地址：'
Write-Host "  https://github.com/$owner/$repo"
Write-Host '============================================'
