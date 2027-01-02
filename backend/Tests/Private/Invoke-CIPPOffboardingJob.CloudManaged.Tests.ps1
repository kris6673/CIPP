BeforeAll {
    $RepoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))
    function New-GraphGetRequest { param($uri, $tenantid) }
    function Get-CIPPTextReplacement { param($TenantFilter, $Text, [switch]$EscapeForJson) }
    function Start-CIPPOrchestrator { param($InputObject) }
    function Write-LogMessage { param($API, $tenant, $message, $sev, $headers, $LogData) }
    function Get-CippException { param($Exception) @{ NormalizedError = "$Exception" } }
    . (Join-Path $RepoRoot 'Modules/CIPPCore/Public/Test-CIPPHtmlIsEmpty.ps1')
    . (Join-Path $RepoRoot 'Modules/CIPPCore/Public/Invoke-CIPPOffboardingJob.ps1')
}

Describe 'Invoke-CIPPOffboardingJob convert to cloud managed' {
    BeforeEach {
        $script:CapturedInput = $null
        $script:Synced = $true
        Mock Write-LogMessage { }
        Mock Get-CIPPTextReplacement { $Text }
        Mock New-GraphGetRequest { [pscustomobject]@{ id = 'user-id-1'; displayName = 'Pat Lee'; onPremisesSyncEnabled = $script:Synced; onPremisesImmutableId = 'abc=' } }
        Mock Start-CIPPOrchestrator { $script:CapturedInput = $InputObject; 'orch-1' }
    }

    It 'converts a synced user first and lets Hide from GAL retry' {
        $null = Invoke-CIPPOffboardingJob -TenantFilter 'contoso.com' -Username 'pat@contoso.com' -Options ([pscustomobject]@{ ConvertToCloudManaged = $true; DisableSignIn = $true; HideFromGAL = $true })

        $Batch = @($script:CapturedInput.Batch)
        $Batch[0].Cmdlet | Should -Be 'Set-CIPPCloudManaged'
        $Batch[0].Parameters.Id | Should -Be 'user-id-1'
        $Batch[0].Parameters.IsCloudManaged | Should -BeTrue
        @($Batch | Where-Object Cmdlet -EQ 'Set-CIPPHideFromGAL')[0].Parameters.RetryCount | Should -Be 36
    }

    It 'skips the conversion and the retry for a cloud-only user' {
        $script:Synced = $null
        $null = Invoke-CIPPOffboardingJob -TenantFilter 'contoso.com' -Username 'pat@contoso.com' -Options ([pscustomobject]@{ ConvertToCloudManaged = $true; HideFromGAL = $true })

        $Batch = @($script:CapturedInput.Batch)
        $Batch.Cmdlet | Should -Not -Contain 'Set-CIPPCloudManaged'
        @($Batch | Where-Object Cmdlet -EQ 'Set-CIPPHideFromGAL')[0].Parameters.RetryCount | Should -Be 0
    }

    It 'does not retry Hide from GAL when the conversion is not selected' {
        $null = Invoke-CIPPOffboardingJob -TenantFilter 'contoso.com' -Username 'pat@contoso.com' -Options ([pscustomobject]@{ HideFromGAL = $true })

        @($script:CapturedInput.Batch)[0].Parameters.RetryCount | Should -Be 0
    }
}
