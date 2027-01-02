BeforeAll {
    $RepoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))
    function New-ExoRequest { param($tenantid, $cmdlet, $cmdParams) }
    function Write-LogMessage { param($headers, $API, $tenant, $message, $Sev, $LogData) }
    function Get-CippException { param($Exception) @{ NormalizedError = "$($Exception.Exception.Message)" } }
    . (Join-Path $RepoRoot 'Modules/CIPPCore/Public/Set-CIPPHideFromGAL.ps1')
}

Describe 'Set-CIPPHideFromGAL retry' {
    BeforeEach {
        $script:Calls = 0
        Mock Start-Sleep { }
        Mock Write-LogMessage { }
    }

    It 'fails on the first synced error when no retry count is given' {
        Mock New-ExoRequest { $script:Calls++; throw "The action 'Set-Mailbox', 'HiddenFromAddressListsEnabled', can't be performed on the object because the object is being synchronized from your on-premises organization." }

        { Set-CIPPHideFromGAL -UserId 'pat@contoso.com' -TenantFilter 'contoso.com' -HideFromGAL $true } | Should -Throw '*synchronized from your on-premises*'
        $script:Calls | Should -Be 1
        Should -Invoke Start-Sleep -Times 0 -Exactly
    }

    It 'retries the synced error until Exchange accepts the change' {
        Mock New-ExoRequest { $script:Calls++; if ($script:Calls -lt 3) { throw 'the object is being synchronized from your on-premises organization.' } }

        Set-CIPPHideFromGAL -UserId 'pat@contoso.com' -TenantFilter 'contoso.com' -HideFromGAL $true -RetryCount 36 | Should -Be 'Successfully hidden pat@contoso.com from GAL.'
        $script:Calls | Should -Be 3
        Should -Invoke Start-Sleep -Times 2 -Exactly -ParameterFilter { $Seconds -eq 5 }
    }

    It 'gives up after the retry count' {
        Mock New-ExoRequest { $script:Calls++; throw 'the object is being synchronized from your on-premises organization.' }

        { Set-CIPPHideFromGAL -UserId 'pat@contoso.com' -TenantFilter 'contoso.com' -HideFromGAL $true -RetryCount 3 } | Should -Throw
        $script:Calls | Should -Be 4
        Should -Invoke Write-LogMessage -Times 1 -Exactly -ParameterFilter { $Sev -eq 'Error' }
    }

    It 'does not retry other errors' {
        Mock New-ExoRequest { $script:Calls++; throw "Couldn't find object 'pat@contoso.com'." }

        { Set-CIPPHideFromGAL -UserId 'pat@contoso.com' -TenantFilter 'contoso.com' -HideFromGAL $true -RetryCount 36 } | Should -Throw
        $script:Calls | Should -Be 1
    }
}
