param([switch]$BuildOnly)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object Windows.Forms.Form -Property @{
    Text = 'ISS ADTF Data Tool'; StartPosition = 'CenterScreen'
    Size = [Drawing.Size]::new(960, 680); MinimumSize = [Drawing.Size]::new(740, 500)
    Font = [Drawing.Font]::new('Segoe UI', 10)
}
$layout = New-Object Windows.Forms.TableLayoutPanel -Property @{
    Dock = 'Fill'; Padding = [Windows.Forms.Padding]::new(12); ColumnCount = 3; RowCount = 5
}
[void]$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute', 148))
[void]$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent', 100))
[void]$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute', 100))
foreach ($height in @(76, 36)) {
    [void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute', $height))
}
[void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('AutoSize'))
[void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent', 100))
[void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute', 30))
$form.Controls.Add($layout)

function Add-FolderRow($caption, $initialPath, $row, [switch]$Multiple) {
    $label = New-Object Windows.Forms.Label -Property @{ Text = $caption; Dock = 'Fill'; TextAlign = 'MiddleLeft' }
    $inputBox = New-Object Windows.Forms.TextBox -Property @{ Text = $initialPath; Dock = 'Fill'; AccessibleName = $caption }
    $browse = New-Object Windows.Forms.Button -Property @{ Text = 'Browse...'; Dock = 'Fill'; Tag = $inputBox; AccessibleName = "Browse $caption" }
    if ($Multiple) {
        $inputBox.Multiline = $true
        $inputBox.WordWrap = $false
        $inputBox.ScrollBars = 'Both'
        $inputBox.AccessibleDescription = 'Enter one recording folder path per line.'
        $browse.Text = 'Add folder...'
        $browse.AccessibleName = 'Add recording folder'
        $browse.Dock = 'Top'
        $browse.Height = 30
    }
    $browse.Add_Click({
        param($sender, $eventArgs)
        $target = $sender.Tag
        $dialog = New-Object Windows.Forms.FolderBrowserDialog -Property @{ ShowNewFolderButton = $false }
        try {
            $paths = @(Get-FolderPaths $target.Text)
            if ($paths.Count) { $dialog.SelectedPath = $paths[-1] }
            if ($dialog.ShowDialog($form) -eq 'OK') {
                if (-not $target.Multiline) {
                    $target.Text = $dialog.SelectedPath
                } elseif ($paths -notcontains $dialog.SelectedPath) {
                    $target.Lines = @($paths + $dialog.SelectedPath)
                    $target.SelectionStart = $target.TextLength
                    $target.ScrollToCaret()
                }
            }
        } finally { $dialog.Dispose() }
    })
    $layout.Controls.Add($label, 0, $row)
    $layout.Controls.Add($inputBox, 1, $row)
    $layout.Controls.Add($browse, 2, $row)
    $inputBox
}

function Get-FolderPaths([string]$text) {
    $text -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
}

$defaultRecordings = Join-Path $PSScriptRoot '20261029\Data'
if (-not (Test-Path -LiteralPath $defaultRecordings -PathType Container)) { $defaultRecordings = '' }
$recordingsFolder = Add-FolderRow 'Recording folders' $defaultRecordings 0 -Multiple
$xmlFolder = Add-FolderRow 'Calibration XML folder' 'E:\temp' 1
$toolbar = New-Object Windows.Forms.FlowLayoutPanel -Property @{
    Dock = 'Fill'; WrapContents = $true; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
}
$layout.Controls.Add($toolbar, 0, 2)
$layout.SetColumnSpan($toolbar, 3)
$buttons = @{}
$actionGroups = [ordered]@{
    'Recordings' = @('Load folders', 'Select all', 'Clear selection')
    'Calibration attachments' = @('Check attachment', 'Attach to selected', 'Replace to selected', 'Remove attached XML', 'Extract calibration files')
    'Streams' = @('Analyze recording', 'Check sample readability', 'Repair recordings')
}
foreach ($title in $actionGroups.Keys) {
    $group = New-Object Windows.Forms.GroupBox -Property @{ Text = $title; AutoSize = $true; AutoSizeMode = 'GrowAndShrink' }
    $actions = New-Object Windows.Forms.FlowLayoutPanel -Property @{
        Dock = 'Fill'; WrapContents = $false; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
    }
    foreach ($caption in $actionGroups[$title]) {
        $button = New-Object Windows.Forms.Button -Property @{ Text = $caption; AutoSize = $true; Height = 30 }
        $actions.Controls.Add($button)
        $buttons[$caption] = $button
    }
    if ($title -eq 'Streams') {
        $streamControls = New-Object Windows.Forms.FlowLayoutPanel -Property @{
            Dock = 'Fill'; FlowDirection = 'TopDown'; WrapContents = $false; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
        }
        $actions.Dock = 'None'
        $streamControls.Controls.Add($actions)
        $referenceRow = New-Object Windows.Forms.FlowLayoutPanel -Property @{
            WrapContents = $false; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
        }
        $referenceLabel = New-Object Windows.Forms.Label -Property @{ Text = 'Reference recording'; Width = 150; Anchor = 'Left'; TextAlign = 'MiddleLeft' }
        $referencePath = New-Object Windows.Forms.TextBox -Property @{ Width = 235; AccessibleName = 'Reference recording' }
        $browseReference = New-Object Windows.Forms.Button -Property @{ Text = 'Browse...'; AutoSize = $true; AccessibleName = 'Browse for reference recording' }
        $referenceRow.Controls.AddRange(@($referenceLabel, $referencePath, $browseReference))
        $streamControls.Controls.Add($referenceRow)
        $repairOutputRow = New-Object Windows.Forms.FlowLayoutPanel -Property @{
            WrapContents = $false; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
        }
        $repairOutputLabel = New-Object Windows.Forms.Label -Property @{ Text = 'Repair output folder'; Width = 150; Anchor = 'Left'; TextAlign = 'MiddleLeft' }
        $repairOutputPath = New-Object Windows.Forms.TextBox -Property @{ Width = 235; AccessibleName = 'Repair output folder' }
        $browseRepairOutput = New-Object Windows.Forms.Button -Property @{ Text = 'Browse...'; AutoSize = $true; AccessibleName = 'Browse for repair output folder' }
        $repairOutputRow.Controls.AddRange(@($repairOutputLabel, $repairOutputPath, $browseRepairOutput))
        $streamControls.Controls.Add($repairOutputRow)
        $group.Controls.Add($streamControls)
    } else {
        $group.Controls.Add($actions)
    }
    $toolbar.Controls.Add($group)
}

$split = New-Object Windows.Forms.SplitContainer -Property @{ Dock = 'Fill'; SplitterWidth = 8 }
$layout.Controls.Add($split, 0, 3)
$layout.SetColumnSpan($split, 3)
$recordings = New-Object Windows.Forms.ListView -Property @{
    Dock = 'Fill'; CheckBoxes = $true; View = 'Details'; HeaderStyle = 'None'; FullRowSelect = $true
    MultiSelect = $false; AccessibleName = 'Recordings'
}
[void]$recordings.Columns.Add('Recording')
$split.Panel1.Controls.Add($recordings)
$output = New-Object Windows.Forms.RichTextBox -Property @{
    Dock = 'Fill'; ReadOnly = $true; BackColor = [Drawing.Color]::White; DetectUrls = $false
    Font = [Drawing.Font]::new('Consolas', 10); AccessibleName = 'Operation results'
}
$split.Panel2.Controls.Add($output)
$status = New-Object Windows.Forms.Label -Property @{ Dock = 'Fill'; TextAlign = 'MiddleLeft'; AutoEllipsis = $true }
$layout.Controls.Add($status, 0, 4)
$layout.SetColumnSpan($status, 2)
$stopButton = New-Object Windows.Forms.Button -Property @{ Text = 'Stop'; Dock = 'Fill'; Enabled = $false }
$layout.Controls.Add($stopButton, 2, 4)

$timer = New-Object Windows.Forms.Timer -Property @{ Interval = 100 }
$state = @{ Process = $null; Tasks = $null; Queue = $null; Current = $null; Mode = ''; Total = 0; Finished = 0; Issues = 0; StopFile = $null; StopRequested = $false }
$engine = Join-Path $PSHOME 'powershell.exe'
$dattool = Join-Path $PSScriptRoot 'runtime\adtf_dattool.exe'
if (-not (Test-Path -LiteralPath $dattool -PathType Leaf)) {
    $dattool = 'C:\Tools\ADTF\Releases\3.19.0\bin\adtf_dattool.exe'
}

function Write-Result($line) {
    $output.SelectionStart = $output.TextLength
    $output.SelectionColor = switch -Regex ($line) {
        '^OK(?:$|:)|^Verified recording:' { [Drawing.Color]::DarkGreen; break }
        '^WARNING:' { [Drawing.Color]::DarkGoldenrod; break }
        '^FAILED:|^Error:' { [Drawing.Color]::Firebrick; break }
        default { [Drawing.Color]::FromArgb(35, 42, 49) }
    }
    $output.AppendText($line + [Environment]::NewLine)
    $output.ScrollToCaret()
}

function Load-Recordings {
    $recordings.Items.Clear()
    $paths = @(Get-FolderPaths $recordingsFolder.Text)
    if (-not $paths.Count) { $status.Text = 'Select at least one recording folder.'; return }

    $filesByPath = @{}
    $scanErrorCount = 0
    foreach ($path in $paths) {
        $folderErrors = @()
        $found = $false
        try {
            $folder = Get-Item -LiteralPath $path -Force
            if (-not $folder.PSIsContainer -or $folder.PSProvider.Name -ne 'FileSystem') { throw "Not a recording folder: $path" }
            Get-ChildItem -LiteralPath $folder.FullName -Filter '*.adtfdat' -File -Recurse -Force -ErrorAction SilentlyContinue -ErrorVariable +folderErrors |
                Where-Object Extension -eq '.adtfdat' | ForEach-Object {
                    $filesByPath[$_.FullName] = $_
                    $found = $true
                }
        } catch { $folderErrors += $_ }
        if ($folderErrors.Count) {
            $scanErrorCount += $folderErrors.Count
            Write-Result "Error: Could not fully scan $path"
            foreach ($folderError in $folderErrors) {
                Write-Result ('Error: ' + $folderError.Exception.Message)
                if ($folderError.Exception -is [System.Management.Automation.DriveNotFoundException]) {
                    Write-Result 'Use the full network path (\\server\share\...) or reconnect the drive in the Windows session running the GUI.'
                }
            }
        } elseif (-not $found) {
            Write-Result "WARNING: No .adtfdat files found under $path"
        }
    }
    $recordings.BeginUpdate()
    try {
        foreach ($file in ($filesByPath.Values | Sort-Object Name, FullName)) {
            $row = $recordings.Items.Add(('{0}  [{1}]' -f $file.Name, $file.DirectoryName))
            $row.Tag = @{ File = $file; FailedChecks = @{} }
        }
    } finally { $recordings.EndUpdate() }
    $recordings.AutoResizeColumn(0, 'ColumnContent')
    $status.Text = "$($recordings.Items.Count) recordings"
    if ($scanErrorCount) {
        $status.Text += " ($scanErrorCount scan errors; see results)"
    } elseif (-not $recordings.Items.Count) {
        $status.Text += ' (see results)'
    }
}

function Set-OperationRunning([bool]$running) {
    foreach ($control in $layout.Controls) {
        if ($control -ne $stopButton -and $control -ne $status) { $control.Enabled = -not $running }
    }
    $stopButton.Enabled = $running
}

function Start-NextRecording {
    while (-not $state.StopRequested -and $state.Queue.Count) {
        $state.Current = $state.Queue.Dequeue()
        $item = $state.Current.Tag.File
        $archive = $null
        Write-Result "[$($state.Mode)] $($item.Name)"
        $status.Text = "$($state.Mode): $($item.Name) ($($state.Total - $state.Queue.Count) of $($state.Total))"
        try {
            $info = New-Object Diagnostics.ProcessStartInfo -Property @{
                FileName = $engine; UseShellExecute = $false; CreateNoWindow = $true
                RedirectStandardOutput = $true; RedirectStandardError = $true
            }
            $info.EnvironmentVariables['DATTOOL'] = $dattool
            $info.EnvironmentVariables['ADTF_STOP_FILE'] = $state.StopFile
            if ($state.Mode -in @('Check', 'Extract')) {
                $scriptFile = Join-Path $PSScriptRoot 'check_attachment_archive.ps1'
                $archive = Join-Path ([IO.Path]::GetTempPath()) ('adtf-gui-' + [guid]::NewGuid() + '.tar.gz')
                $info.EnvironmentVariables['CHECK_RECORDING'] = $item.FullName
                $info.EnvironmentVariables['CHECK_ARCHIVE'] = $archive
                $info.EnvironmentVariables['TARTOOL'] = Join-Path $env:SystemRoot 'System32\tar.exe'
                if ($state.Mode -eq 'Extract') { $info.EnvironmentVariables['XML_FOLDER'] = $state.XmlPath }
            } elseif ($state.Mode -in @('Analyze recording', 'Check sample readability', 'Repair')) {
                $scriptFile = Join-Path $PSScriptRoot 'check_adtf_streams.ps1'
                $info.EnvironmentVariables['CHECK_RECORDING'] = $item.FullName
                if ($state.Mode -eq 'Repair') {
                    $info.EnvironmentVariables['ADTF_REPAIR_REFERENCE'] = $state.ReferencePath
                    $info.EnvironmentVariables['ADTF_REPAIR_OUTPUT_FOLDER'] = $state.RepairOutputPath
                }
            } else {
                $scriptFile = Join-Path $PSScriptRoot 'attach_calibration.ps1'
                $info.EnvironmentVariables['ADTF_FILE'] = $item.FullName
                if ($state.Mode -ne 'Remove') { $info.EnvironmentVariables['XML_FOLDER'] = $state.XmlPath }
                foreach ($key in @($info.EnvironmentVariables.Keys)) {
                    if ($key -match '^XML_FILE(?:_[1-9]\d*)?$') { $info.EnvironmentVariables.Remove($key) }
                }
            }
            $info.Arguments = '-NoProfile -NonInteractive -File "{0}"' -f $scriptFile
            if ($state.Mode -eq 'Extract') { $info.Arguments += ' -Extract' }
            if ($state.Mode -eq 'Replace') { $info.Arguments += ' -Replace' }
            if ($state.Mode -eq 'Remove') { $info.Arguments += ' -Remove' }
            if ($state.Mode -eq 'Check sample readability') { $info.Arguments += ' -CheckReadability' }
            if ($state.Mode -eq 'Repair') { $info.Arguments += ' -Repair' }
            $state.Process = [Diagnostics.Process]::Start($info)
            $state.Tasks = @($state.Process.StandardOutput.ReadToEndAsync(), $state.Process.StandardError.ReadToEndAsync())
            $state.Archive = $archive
            return
        } catch {
            $state.Finished++
            $state.Issues++
            Write-Result ('Error: ' + $_.Exception.Message)
        }
    }
    $timer.Stop()
    Set-OperationRunning $false
    if ($state.Mode -in @('Attach', 'Replace', 'Remove', 'Repair')) { Load-Recordings }
    if ($state.StopRequested) {
        Remove-Item -LiteralPath $state.StopFile -Force -ErrorAction SilentlyContinue
        $message = if ($state.Finished -lt $state.Total) {
            "$($state.Mode) stopped: $($state.Finished) of $($state.Total) recordings processed."
        } else {
            "Stop requested, but $($state.Mode) had already finished."
        }
        $status.Text = $message
        Write-Result $message
    } else {
        $status.Text = "$($state.Mode) complete: $($state.Total) processed, $($state.Issues) with issues."
    }
}

function Start-Operation($mode) {
    $rows = @($recordings.CheckedItems)
    if (-not $rows.Count) { $status.Text = 'No ADTFDAT file is selected.'; return }
    if ($mode -eq 'Repair') {
        if (-not $referencePath.Text.Trim()) { $status.Text = 'Choose a reference recording in the Streams group.'; return }
        try {
            $reference = Get-Item -LiteralPath $referencePath.Text.Trim()
            if ($reference.PSIsContainer -or $reference.Extension -ne '.adtfdat') { throw 'Choose an ADTFDAT reference recording.' }
            if ($rows.Where({ $_.Tag.File.FullName -eq $reference.FullName }).Count) { throw 'The reference recording cannot also be selected for repair.' }
            $state.ReferencePath = $reference.FullName
            $state.RepairOutputPath = ''
            if ($repairOutputPath.Text.Trim()) {
                $destination = Get-Item -LiteralPath $repairOutputPath.Text.Trim()
                if (-not $destination.PSIsContainer -or $destination.PSProvider.Name -ne 'FileSystem') { throw 'Choose a repair output folder.' }
                $state.RepairOutputPath = $destination.FullName
            }
        } catch { $status.Text = $_.Exception.Message; return }
    }
    if ($mode -eq 'Remove') {
        $answer = [Windows.Forms.MessageBox]::Show($form,
            "Remove all attached XML files from $($rows.Count) selected recording(s)?`nThe recordings are modified in place.",
            'Remove attached XML', 'YesNo', 'Warning')
        if ($answer -ne 'Yes') { return }
    }
    if ($mode -in @('Attach', 'Replace', 'Extract')) {
        try {
            $folder = Get-Item -LiteralPath $xmlFolder.Text.Trim()
            if (-not $folder.PSIsContainer) { throw 'Select a calibration XML folder.' }
            if ($mode -ne 'Extract' -and -not (Get-ChildItem -LiteralPath $folder.FullName -Filter '*.xml' -File | Where-Object Extension -eq '.xml' | Select-Object -First 1)) {
                throw 'No XML files were found in the calibration folder.'
            }
            $state.XmlPath = $folder.FullName
        } catch { $status.Text = $_.Exception.Message; return }
    }
    $output.Clear()
    $state.Queue = New-Object 'System.Collections.Generic.Queue[object]'
    foreach ($row in $rows) { $state.Queue.Enqueue($row) }
    $state.Mode = $mode
    $state.Total = $rows.Count
    $state.Finished = 0
    $state.Issues = 0
    $state.StopRequested = $false
    $state.StopFile = Join-Path ([IO.Path]::GetTempPath()) ('adtf-stop-' + [guid]::NewGuid())
    Set-OperationRunning $true
    $timer.Start()
    Start-NextRecording
}

$timer.Add_Tick({
    if (-not $state.Process.HasExited -or @($state.Tasks | Where-Object { -not $_.IsCompleted }).Count) { return }
    foreach ($task in $state.Tasks) {
        if ($task.IsFaulted) { Write-Result ('Error: ' + $task.Exception.GetBaseException().Message); continue }
        foreach ($line in ($task.Result -split '\r?\n')) {
            if ($line -and (-not $state.Archive -or $line -notmatch '^Archive: ')) { Write-Result $line }
        }
    }
    $cancelled = $state.StopRequested -and $state.Process.ExitCode -eq 2
    if (-not $cancelled) {
        $state.Finished++
        if ($state.Mode -in @('Check', 'Analyze recording', 'Check sample readability')) {
            $row = $state.Current
            if ($state.Process.ExitCode -ne 0) {
                $row.Tag.FailedChecks[$state.Mode] = $true
            } else {
                $row.Tag.FailedChecks.Remove($state.Mode)
            }
            $row.ForeColor = if ($row.Tag.FailedChecks.Count) { [Drawing.Color]::Firebrick } else { $recordings.ForeColor }
        }
    }
    if (-not $cancelled -and $state.Process.ExitCode -ne 0) {
        $state.Issues++
        if ($state.Mode -in @('Attach', 'Replace', 'Remove')) { Write-Result 'FAILED: Attachment was not completed.' }
    }
    $state.Process.Dispose()
    $state.Process = $null
    if ($state.Archive) { Remove-Item -LiteralPath $state.Archive -ErrorAction SilentlyContinue }
    Write-Result ''
    Start-NextRecording
})

$buttons['Load folders'].Add_Click({ Load-Recordings })
$buttons['Select all'].Add_Click({ foreach ($row in $recordings.Items) { $row.Checked = $true } })
$buttons['Clear selection'].Add_Click({ foreach ($row in $recordings.Items) { $row.Checked = $false } })
$buttons['Check attachment'].Add_Click({ Start-Operation 'Check' })
$buttons['Extract calibration files'].Add_Click({ Start-Operation 'Extract' })
$buttons['Analyze recording'].Add_Click({ Start-Operation 'Analyze recording' })
$buttons['Check sample readability'].Add_Click({ Start-Operation 'Check sample readability' })
$browseReference.Add_Click({
    $dialog = New-Object Windows.Forms.OpenFileDialog -Property @{
        Title = 'Choose a reference recording'; Filter = 'ADTF recordings (*.adtfdat)|*.adtfdat'; CheckFileExists = $true
    }
    try {
        foreach ($path in (Get-FolderPaths $recordingsFolder.Text)) {
            if (Test-Path -LiteralPath $path -PathType Container -ErrorAction SilentlyContinue) {
                $dialog.InitialDirectory = $path
                break
            }
        }
        if ($dialog.ShowDialog($form) -eq 'OK') { $referencePath.Text = $dialog.FileName }
    } finally { $dialog.Dispose() }
})
$buttons['Repair recordings'].Add_Click({ Start-Operation 'Repair' })
$browseRepairOutput.Add_Click({
    $dialog = New-Object Windows.Forms.FolderBrowserDialog -Property @{ ShowNewFolderButton = $true }
    try {
        $dialog.SelectedPath = $repairOutputPath.Text
        if ($dialog.ShowDialog($form) -eq 'OK') { $repairOutputPath.Text = $dialog.SelectedPath }
    } finally { $dialog.Dispose() }
})
$buttons['Attach to selected'].Add_Click({ Start-Operation 'Attach' })
$buttons['Replace to selected'].Add_Click({ Start-Operation 'Replace' })
$buttons['Remove attached XML'].Add_Click({ Start-Operation 'Remove' })
$stopButton.Add_Click({
    try {
        [IO.File]::WriteAllText($state.StopFile, '')
        $state.StopRequested = $true
        $stopButton.Enabled = $false
        $status.Text = "Stopping $($state.Mode) after the current step..."
    } catch { Write-Result ('Error: Could not request stop. ' + $_.Exception.Message) }
})
$recordingsFolder.Add_TextChanged({ $recordings.Items.Clear(); $status.Text = 'Load the selected recording folders.' })
$form.Add_Shown({ $split.SplitterDistance = [int]($split.Width * 0.36) })
$form.Add_FormClosing({ param($sender, $eventArgs) if ($timer.Enabled) { $eventArgs.Cancel = $true } })
Load-Recordings

if (-not $BuildOnly) {
    try { [Windows.Forms.Application]::Run($form) } finally { $timer.Dispose(); $form.Dispose() }
}