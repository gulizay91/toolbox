if ($Host.Name -ne 'ConsoleHost' -or $global:TerminalStats) { return }

$commandLine = [Environment]::GetCommandLineArgs()
if ($commandLine -match '^-(noni|noninteractive)$') { return }
if (($commandLine -match '^-(c|command|f|file|e|ec|encodedcommand)$') -and -not ($commandLine -match '^-noexit$')) { return }

$global:TerminalStats = [hashtable]::Synchronized(@{
    Busy = $false
    Title = $null
    Written = $null
    Prompt = $function:prompt
    History = $null
})

function global:prompt {
    $global:NVS_ORIGINAL_LASTEXECUTIONSTATUS = $?
    $global:TerminalStats.Busy = $false
    if ($global:TerminalStats.Title) {
        [Console]::Title = $global:TerminalStats.Title
        $global:TerminalStats.Written = $global:TerminalStats.Title
    }
    (& $global:TerminalStats.Prompt) -replace '\x1b\][012];.*?(\x07|\x1b\\)', ''
}

if (Get-Command Set-PSReadLineOption -ErrorAction SilentlyContinue) {
    $global:TerminalStats.History = (Get-PSReadLineOption).AddToHistoryHandler
    Set-PSReadLineOption -AddToHistoryHandler {
        param([string]$line)
        $global:TerminalStats.Busy = $true
        if ($global:TerminalStats.History) { return $global:TerminalStats.History.Invoke($line) }
        $true
    }
}

$runspace = [runspacefactory]::CreateRunspace()
$runspace.Open()
$runspace.SessionStateProxy.SetVariable('state', $global:TerminalStats)
$worker = [powershell]::Create()
$worker.Runspace = $runspace
[void]$worker.AddScript({
    function Show-Title([string]$title) {
        $state.Title = $title
        if (-not $state.Busy -or [Console]::Title -eq $state.Written) {
            [Console]::Title = $title
            $state.Written = $title
        }
    }

    Add-Type -AssemblyName Microsoft.VisualBasic
    $memory = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
    $totalMb = $memory.TotalPhysicalMemory / 1MB
    Show-Title ('CPU -- RAM {0:N0}%' -f (100 - 100 * $memory.AvailablePhysicalMemory / $memory.TotalPhysicalMemory))

    $paths = '\Processor Information(_Total)\% Processor Utility',
        '\Processor(_Total)\% Processor Time',
        '\Memory\Available MBytes',
        '\PhysicalDisk(_Total)\% Idle Time',
        '\Network Interface(*)\Bytes Received/sec',
        '\Network Interface(*)\Bytes Sent/sec'
    $down = [char]0x2193
    $up = [char]0x2191

    & {
        Get-Counter -Counter $paths -SampleInterval 1 -MaxSamples 1 -ErrorAction SilentlyContinue
        Get-Counter -Counter $paths -SampleInterval 2 -Continuous -ErrorAction SilentlyContinue
    } | ForEach-Object {
        $cpu = 0; $busy = 0; $available = 0; $idle = 100; $rx = 0; $tx = 0
        foreach ($s in $_.CounterSamples) {
            switch -Wildcard ($s.Path) {
                '*% processor utility' { $cpu = [Math]::Min(100, $s.CookedValue) }
                '*% processor time' { $busy = $s.CookedValue }
                '*available mbytes' { $available = $s.CookedValue }
                '*% idle time' { $idle = $s.CookedValue }
                '*bytes received/sec' { $rx = [Math]::Max($rx, $s.CookedValue) }
                '*bytes sent/sec' { $tx = [Math]::Max($tx, $s.CookedValue) }
            }
        }
        $ram = 100 - 100 * $available / $totalMb
        $disk = [Math]::Max(0, [Math]::Min(100, 100 - $idle))
        Show-Title ('CPU {0:N0}/{1:N0}% RAM {2:N0}% DSK {3:N0}% {4}{5:N1} {6}{7:N1} Mb' -f $cpu, $busy, $ram, $disk, $down, ($rx * 8 / 1MB), $up, ($tx * 8 / 1MB))
    }
})
$global:TerminalStats.Worker = $worker
$global:TerminalStats.Handle = $worker.BeginInvoke()
Remove-Variable commandLine, runspace, worker