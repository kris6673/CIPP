function Set-CIPPHideFromGAL {
    [CmdletBinding()]
    param (
        $UserId,
        $TenantFilter,
        $APIName = 'Hide From Address List',
        [bool]$HideFromGAL,
        $Headers,
        # Extra attempts, 5 seconds apart, while Exchange still treats a just-converted user as synced from on-premises
        [int]$RetryCount = 0
    )
    $Text = if ($HideFromGAL) { 'hidden' } else { 'unhidden' }
    $Attempt = 0
    while ($true) {
        try {
            $null = New-ExoRequest -tenantid $TenantFilter -cmdlet 'Set-Mailbox' -cmdParams @{Identity = $UserId ; HiddenFromAddressListsEnabled = $HideFromGAL }
            $Result = "Successfully $Text $($UserId) from GAL."
            Write-LogMessage -headers $Headers -API $APIName -tenant $($TenantFilter) -message $Result -Sev Info
            return $Result
        } catch {
            if ($Attempt -lt $RetryCount -and $_.Exception.Message -match 'synchronized from your on-premises') {
                $Attempt++
                Start-Sleep -Seconds 5
                continue
            }
            $ErrorMessage = Get-CippException -Exception $_
            $Message = "Failed to set $($UserId) to $Text in GAL. Error: $($ErrorMessage.NormalizedError)"
            Write-LogMessage -headers $Headers -API $APIName -message $Message -Sev 'Error' -tenant $TenantFilter -LogData $ErrorMessage
            throw $Message
        }
    }
}
