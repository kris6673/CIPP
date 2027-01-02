function Test-CIPPUserOnPremisesSynced {
    <#
    .SYNOPSIS
        Whether on-premises AD is still the source of authority for a user.
    .DESCRIPTION
        onPremisesSyncEnabled stays true for up to a minute after a user is switched to cloud managed, so for a
        synced user the source of authority is read as well. A user whose source of authority cannot be read
        counts as synced.
    #>
    [CmdletBinding()]
    param (
        $TenantFilter,
        $UserID
    )
    # A guest's name holds '#EXT#', which must be escaped in the address.
    $UserPath = [uri]::EscapeDataString($UserID)
    $User = New-GraphGetRequest -uri "https://graph.microsoft.com/v1.0/users/$($UserPath)?`$select=onPremisesSyncEnabled" -noPagination $true -tenantid $TenantFilter
    if ($User.onPremisesSyncEnabled -ne $true) { return $false }
    try {
        $SyncBehavior = New-GraphGetRequest -uri "https://graph.microsoft.com/v1.0/users/$UserPath/onPremisesSyncBehavior" -noPagination $true -tenantid $TenantFilter
        return $SyncBehavior.isCloudManaged -ne $true
    } catch {
        return $true
    }
}
