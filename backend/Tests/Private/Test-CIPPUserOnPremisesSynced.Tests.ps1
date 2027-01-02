BeforeAll {
    $RepoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))
    function New-GraphGetRequest { param($uri, $tenantid, $noPagination) }
    . (Join-Path $RepoRoot 'Modules/CIPPCore/Public/Test-CIPPUserOnPremisesSynced.ps1')
}

Describe 'Test-CIPPUserOnPremisesSynced' {
    It 'is false for a cloud-only user without reading its source of authority' {
        Mock New-GraphGetRequest { [pscustomobject]@{ onPremisesSyncEnabled = $null } }

        Test-CIPPUserOnPremisesSynced -TenantFilter 'contoso.com' -UserID 'pat@contoso.com' | Should -BeFalse
        Should -Invoke New-GraphGetRequest -Times 1 -Exactly
    }

    It 'is false for a synced user already switched to cloud managed' {
        Mock New-GraphGetRequest { [pscustomobject]@{ onPremisesSyncEnabled = $true } }
        Mock New-GraphGetRequest { [pscustomobject]@{ isCloudManaged = $true } } -ParameterFilter { $uri -like '*/onPremisesSyncBehavior' }

        Test-CIPPUserOnPremisesSynced -TenantFilter 'contoso.com' -UserID 'pat@contoso.com' | Should -BeFalse
    }

    It 'is true for a synced user still managed on-premises' {
        Mock New-GraphGetRequest { [pscustomobject]@{ onPremisesSyncEnabled = $true } }
        Mock New-GraphGetRequest { [pscustomobject]@{ isCloudManaged = $false } } -ParameterFilter { $uri -like '*/onPremisesSyncBehavior' }

        Test-CIPPUserOnPremisesSynced -TenantFilter 'contoso.com' -UserID 'pat@contoso.com' | Should -BeTrue
    }

    It 'is true when the source of authority cannot be read' {
        Mock New-GraphGetRequest { [pscustomobject]@{ onPremisesSyncEnabled = $true } }
        Mock New-GraphGetRequest { throw 'Forbidden' } -ParameterFilter { $uri -like '*/onPremisesSyncBehavior' }

        Test-CIPPUserOnPremisesSynced -TenantFilter 'contoso.com' -UserID 'pat@contoso.com' | Should -BeTrue
    }
}
